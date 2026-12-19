#Requires -Version 7.0
<#
.SYNOPSIS
    Lab 10 - fleet report pipeline.

.DESCRIPTION
    1. Collects live data (hostname, OS, memory, free disk, uptime, user) from
       the machine the script runs on.
    2. Reads input/staff.csv and input/inventory.csv.
    3. Cleans the staff list: trims values, lower-cases e-mail, maps department
       spellings, repairs dates, flags empty required fields, removes duplicates.
    4. Joins every person to a machine on Hostname, finds machines with no owner
       and machines that need attention.
    5. Writes output/fleet-clean.csv and output/fleet-report.html.

    Every path is built from $PSScriptRoot, so the script works from any folder.

.EXAMPLE
    PS> & 'C:\repo\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$Inv = [System.Globalization.CultureInfo]::InvariantCulture

# ---------------------------------------------------------------------------
# Paths - all relative to the script itself, never to the current folder
# ---------------------------------------------------------------------------
$LabRoot   = Split-Path -Path $PSScriptRoot -Parent          # ...\lab10-pipeline
$InputDir  = Join-Path $LabRoot 'input'
$OutputDir = Join-Path $LabRoot 'output'
$StaffPath = Join-Path $InputDir 'staff.csv'
$InvPath   = Join-Path $InputDir 'inventory.csv'
$CsvOut    = Join-Path $OutputDir 'fleet-clean.csv'
$HtmlOut   = Join-Path $OutputDir 'fleet-report.html'

foreach ($p in $StaffPath, $InvPath) {
    if (-not (Test-Path -LiteralPath $p)) { throw "Input file not found: $p" }
}
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
$Departments = 'IT', 'Finance', 'HR', 'Sales', 'Logistics'

# Lookup table: normalised spelling (lower case, single spaces) -> department.
# Add every spelling you found with:  Group-Object Department -CaseSensitive
# A spelling that is NOT in this table is flagged, never guessed.
$DeptLookup = @{
    'it'                     = 'IT'
    'i.t.'                   = 'IT'
    'i.t'                    = 'IT'
    'information technology' = 'IT'
    'it department'          = 'IT'
    'finance'                = 'Finance'
    'finances'               = 'Finance'
    'fin'                    = 'Finance'
    'finance department'     = 'Finance'
    'hr'                     = 'HR'
    'h.r.'                   = 'HR'
    'h.r'                    = 'HR'
    'human resources'        = 'HR'
    'sales'                  = 'Sales'
    'sale'                   = 'Sales'
    'sales department'       = 'Sales'
    'logistics'              = 'Logistics'
    'logistic'               = 'Logistics'
}

# Column names used in inventory.csv. If your file uses other names,
# change them here only (check with: Import-Csv .\input\inventory.csv | Get-Member).
$InvCol = @{
    Hostname   = 'Hostname'
    OS         = 'OS'
    MemoryGB   = 'MemoryGB'
    FreeDiskGB = 'FreeDiskGB'
    UptimeDays = 'UptimeDays'
    User       = 'LoggedOnUser'
}

$DateFormats      = [string[]]@('yyyy-MM-dd', 'dd.MM.yyyy')
$MinFreeDiskGB    = 10
$MaxUptimeDays    = 30
$OutputColumns    = 'EmployeeId', 'FullName', 'Department', 'Email', 'Hostname',
                    'HireDate', 'OS', 'MemoryGB', 'FreeDiskGB', 'UptimeDays',
                    'Status', 'Issue'

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
function Get-Text($Value) {
    # Null-safe trim. Import-Csv gives $null for missing cells.
    if ($null -eq $Value) { return '' }
    return ([string]$Value).Trim()
}

function ConvertTo-Number($Value) {
    # CSV values are strings: "7.8" -lt 10 is a string comparison. Parse first.
    $text = (Get-Text $Value) -replace ',', '.'
    $d = 0.0
    if ([double]::TryParse($text, [System.Globalization.NumberStyles]::Float, $Inv, [ref]$d)) {
        return $d
    }
    return $null
}

function Format-Number($Value) {
    if ($null -eq $Value) { return '' }
    return ([double]$Value).ToString('0.0', $Inv)
}

function Get-DeptKey([string]$Text) {
    return ($Text.Trim().ToLowerInvariant() -replace '\s+', ' ')
}

function ConvertTo-GB([double]$Bytes) {
    return [math]::Round($Bytes / 1GB, 1)
}

# ---------------------------------------------------------------------------
# Step 1 - live data from this machine
# ---------------------------------------------------------------------------
function Get-LiveMachine {
    $uptime = Get-Uptime

    if ($IsWindows) {
        $os   = Get-CimInstance -ClassName Win32_OperatingSystem
        $cs   = Get-CimInstance -ClassName Win32_ComputerSystem
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"

        $name      = $env:COMPUTERNAME
        $osText    = "$($os.Caption) $($os.Version)"
        $memBytes  = [double]$cs.TotalPhysicalMemory
        $freeBytes = [double]$disk.FreeSpace
        $user      = $cs.UserName
        if (-not $user) { $user = "$env:USERDOMAIN\$env:USERNAME" }   # e.g. over RDP
    }
    else {
        $name   = [Environment]::MachineName
        $osText = [Environment]::OSVersion.VersionString
        if ($IsMacOS) {
            $memBytes = [double](sysctl -n hw.memsize)
        }
        else {
            $memLine  = (free -b | Select-String -Pattern '^Mem:').Line
            $memBytes = [double](($memLine -split '\s+')[1])
        }
        $freeBytes = [double](Get-PSDrive -Name '/' -PSProvider FileSystem).Free
        $user      = [Environment]::UserName
    }

    return @{
        Hostname   = $name
        OS         = $osText
        MemoryGB   = ConvertTo-GB $memBytes
        FreeDiskGB = ConvertTo-GB $freeBytes
        UptimeDays = [math]::Round($uptime.TotalDays, 1)
        User       = $user
    }
}

# ---------------------------------------------------------------------------
# Read inventory and build the live row with the SAME column names
# ---------------------------------------------------------------------------
$inventoryRaw = @(Import-Csv -LiteralPath $InvPath)
if ($inventoryRaw.Count -eq 0) { throw "inventory.csv is empty: $InvPath" }

$invColumns = $inventoryRaw[0].PSObject.Properties.Name
$missing = 'Hostname', 'OS', 'MemoryGB', 'FreeDiskGB', 'UptimeDays' |
    ForEach-Object { $InvCol[$_] } |
    Where-Object { $_ -notin $invColumns }
if ($missing) {
    throw "inventory.csv has no column(s): $($missing -join ', '). " +
          "Its columns are: $($invColumns -join ', '). Fix `$InvCol at the top of the script."
}

$liveValues = Get-LiveMachine
$liveRow = [ordered]@{}
foreach ($c in $invColumns) { $liveRow[$c] = '' }          # same columns, same order
foreach ($k in $liveValues.Keys) { $liveRow[$InvCol[$k]] = $liveValues[$k] }
$liveMachine = [PSCustomObject]$liveRow

# Machine table: key = upper-case hostname. The live row is added last,
# so it replaces an inventory row for the same machine.
$machines = @{}
$inventorySkipped = 0
foreach ($m in @($inventoryRaw) + $liveMachine) {
    $h = Get-Text $m.($InvCol.Hostname)
    if (-not $h) { $inventorySkipped++; continue }
    $machines[$h.ToUpperInvariant()] = [PSCustomObject]@{
        Hostname   = $h
        OS         = Get-Text $m.($InvCol.OS)
        MemoryGB   = ConvertTo-Number $m.($InvCol.MemoryGB)
        FreeDiskGB = ConvertTo-Number $m.($InvCol.FreeDiskGB)
        UptimeDays = ConvertTo-Number $m.($InvCol.UptimeDays)
        Source     = if ($m -eq $liveMachine) { 'live' } else { 'inventory' }
    }
}

# ---------------------------------------------------------------------------
# Step 3 - clean the staff list
# ---------------------------------------------------------------------------
$staffRaw = @(Import-Csv -LiteralPath $StaffPath)
$rowsIn   = $staffRaw.Count

$lineNo = 1                                   # line 1 is the header
$normalised = foreach ($r in $staffRaw) {
    $lineNo++
    $issues = [System.Collections.Generic.List[string]]::new()

    $id      = Get-Text $r.EmployeeId
    $name    = Get-Text $r.FullName
    $deptRaw = Get-Text $r.Department
    $email   = (Get-Text $r.Email).ToLowerInvariant()
    $hostRaw = Get-Text $r.Hostname
    $dateRaw = Get-Text $r.HireDate

    # Required fields
    if (-not $id)      { $issues.Add('empty EmployeeId') }
    if (-not $name)    { $issues.Add('empty FullName') }
    if (-not $hostRaw) { $issues.Add('empty Hostname') }

    if ($hostRaw -eq 'CHANGE-ME') {
        Write-Warning "Line $lineNo still has Hostname CHANGE-ME - put your own hostname in staff.csv."
    }

    # Department: map through the lookup table, flag anything unknown
    $dept = ''
    if ($deptRaw) {
        $key = Get-DeptKey $deptRaw
        if ($DeptLookup.ContainsKey($key)) {
            $dept = $DeptLookup[$key]
        }
        else {
            $dept = $deptRaw
            $issues.Add("unknown department '$deptRaw'")
        }
    }
    else {
        $issues.Add('empty Department')
    }

    # HireDate: accept only yyyy-MM-dd and dd.MM.yyyy, output yyyy-MM-dd
    $hire = ''
    if ($dateRaw) {
        $dt = [datetime]::MinValue
        $parsed = [datetime]::TryParseExact($dateRaw, $DateFormats, $Inv,
                    [System.Globalization.DateTimeStyles]::None, [ref]$dt)
        if ($parsed -and $dt -le (Get-Date)) {
            $hire = $dt.ToString('yyyy-MM-dd', $Inv)
        }
        elseif ($parsed) {
            $hire = $dt.ToString('yyyy-MM-dd', $Inv)
            $issues.Add("HireDate in the future '$dateRaw'")
        }
        else {
            $hire = $dateRaw
            $issues.Add("bad HireDate '$dateRaw'")
        }
    }
    else {
        $issues.Add('empty HireDate')
    }

    [PSCustomObject]@{
        Line       = $lineNo
        EmployeeId = $id
        FullName   = $name
        Department = $dept
        Email      = $email
        Hostname   = $hostRaw
        HireDate   = $hire
        Issues     = $issues
    }
}

# Duplicates - AFTER normalising, so 'e1001 ' and 'E1001' are the same person.
# Keep the first, count and list the rest. Rows with an empty id are not
# duplicates of each other (they are already flagged).
$seen       = @{}
$duplicates = [System.Collections.Generic.List[object]]::new()
$kept = foreach ($p in $normalised) {
    if ($p.EmployeeId) {
        $k = $p.EmployeeId.ToUpperInvariant()
        if ($seen.ContainsKey($k)) {
            $duplicates.Add([PSCustomObject]@{
                EmployeeId   = $p.EmployeeId
                FullName     = $p.FullName
                Line         = $p.Line
                DuplicateOf  = "line $($seen[$k])"
            })
            continue
        }
        $seen[$k] = $p.Line
    }
    $p
}

# ---------------------------------------------------------------------------
# Step 4 - join, filter, sort, group
# ---------------------------------------------------------------------------
$ownerOf = @{}                                # upper-case hostname -> FullName
$clean = foreach ($p in $kept) {
    $m = $null
    if ($p.Hostname) {                        # never look up an empty key
        $hk = $p.Hostname.ToUpperInvariant()
        if (-not $ownerOf.ContainsKey($hk)) { $ownerOf[$hk] = $p.FullName }
        if ($machines.ContainsKey($hk)) { $m = $machines[$hk] }
        else { $p.Issues.Add('no machine report') }
    }

    [PSCustomObject][ordered]@{
        EmployeeId = $p.EmployeeId
        FullName   = $p.FullName
        Department = $p.Department
        Email      = $p.Email
        Hostname   = $p.Hostname
        HireDate   = $p.HireDate
        OS         = if ($m) { $m.OS } else { '' }
        MemoryGB   = if ($m) { Format-Number $m.MemoryGB } else { '' }
        FreeDiskGB = if ($m) { Format-Number $m.FreeDiskGB } else { '' }
        UptimeDays = if ($m) { Format-Number $m.UptimeDays } else { '' }
        Status     = if ($p.Issues.Count -gt 0) { 'FLAGGED' } else { 'OK' }
        Issue      = $p.Issues -join '; '
    }
}
$clean = @($clean | Sort-Object -Property Department, FullName)

# Machines in the inventory that nobody in the staff list sits at
$noOwner = @($machines.Values |
    Where-Object { -not $ownerOf.ContainsKey($_.Hostname.ToUpperInvariant()) } |
    Sort-Object -Property Hostname |
    Select-Object Hostname, OS,
        @{ n = 'MemoryGB';   e = { Format-Number $_.MemoryGB } },
        @{ n = 'FreeDiskGB'; e = { Format-Number $_.FreeDiskGB } },
        @{ n = 'UptimeDays'; e = { Format-Number $_.UptimeDays } },
        Source)

# Needs attention: < 10 GB free or > 30 days uptime (numbers already cast to [double])
$attention = @(foreach ($m in ($machines.Values | Sort-Object Hostname)) {
    $reasons = @()
    if ($null -eq $m.FreeDiskGB)                         { $reasons += 'FreeDiskGB missing or not a number' }
    elseif ([double]$m.FreeDiskGB -lt $MinFreeDiskGB)    { $reasons += "free disk $(Format-Number $m.FreeDiskGB) GB < $MinFreeDiskGB" }
    if ($null -eq $m.UptimeDays)                         { $reasons += 'UptimeDays missing or not a number' }
    elseif ([double]$m.UptimeDays -gt $MaxUptimeDays)    { $reasons += "uptime $(Format-Number $m.UptimeDays) days > $MaxUptimeDays" }
    if ($reasons) {
        $hk = $m.Hostname.ToUpperInvariant()
        [PSCustomObject]@{
            Hostname   = $m.Hostname
            Owner      = if ($ownerOf.ContainsKey($hk)) { $ownerOf[$hk] } else { '(no owner)' }
            FreeDiskGB = Format-Number $m.FreeDiskGB
            UptimeDays = Format-Number $m.UptimeDays
            Reason     = $reasons -join '; '
        }
    }
})

# Counts - they must add up: in = OK + flagged + duplicates
$flaggedRows = @($clean | Where-Object Status -eq 'FLAGGED')
$okCount     = @($clean | Where-Object Status -eq 'OK').Count
$dupCount    = $duplicates.Count
$checkOk     = ($rowsIn -eq ($okCount + $flaggedRows.Count + $dupCount))

# ---------------------------------------------------------------------------
# Step 5 - export (no Format-Table anywhere before an export)
# ---------------------------------------------------------------------------
$clean |
    Select-Object -Property $OutputColumns |
    Export-Csv -LiteralPath $CsvOut -NoTypeInformation -Encoding utf8BOM

function ConvertTo-Section([string]$Title, $Rows, [string[]]$Props, [string]$Tag = 'h2') {
    $rows  = @($Rows)
    $title = [System.Net.WebUtility]::HtmlEncode($Title)
    $html  = "<$Tag>$title ($($rows.Count))</$Tag>`n"
    if ($rows.Count -eq 0) { return $html + "<p class=`"none`">None.</p>`n" }
    $table = $rows | Select-Object -Property $Props | ConvertTo-Html -Fragment | Out-String
    $table = $table -replace '<td>FLAGGED</td>', '<td class="flag">FLAGGED</td>' `
                    -replace '<td>OK</td>', '<td class="ok">OK</td>'
    return $html + $table
}

$summary = @(
    [PSCustomObject]@{ Metric = 'Rows in';            Value = $rowsIn }
    [PSCustomObject]@{ Metric = 'Duplicates removed'; Value = $dupCount }
    [PSCustomObject]@{ Metric = 'Rows flagged';       Value = $flaggedRows.Count }
    [PSCustomObject]@{ Metric = 'Rows OK';            Value = $okCount }
)
$checkText = "Check: $rowsIn = $okCount OK + $($flaggedRows.Count) flagged + $dupCount duplicates " +
             $(if ($checkOk) { '- adds up.' } else { '- DOES NOT ADD UP!' })

# One section per department: known departments first, then anything unmapped
$deptSections = foreach ($g in ($clean | Group-Object -Property Department |
        Sort-Object { $i = [array]::IndexOf($Departments, $_.Name); if ($i -lt 0) { 99 } else { $i } }, Name)) {
    $label = if ($g.Name) { $g.Name } else { '(no department)' }
    if ($g.Name -notin $Departments) { $label = "$label - not a known department" }
    ConvertTo-Section -Title $label -Rows ($g.Group | Sort-Object FullName) -Tag 'h3' -Props @(
        'EmployeeId', 'FullName', 'Email', 'Hostname', 'HireDate', 'OS',
        'MemoryGB', 'FreeDiskGB', 'UptimeDays', 'Status')
}

$body = @(
    '<h2>Summary</h2>'
    ($summary | ConvertTo-Html -Fragment | Out-String)
    "<p class=`"check`">$([System.Net.WebUtility]::HtmlEncode($checkText))</p>"
    '<h2>Departments</h2>'
    $deptSections
    (ConvertTo-Section -Title "Needs attention (< $MinFreeDiskGB GB free or > $MaxUptimeDays days uptime)" `
        -Rows $attention -Props 'Hostname', 'Owner', 'FreeDiskGB', 'UptimeDays', 'Reason')
    (ConvertTo-Section -Title 'Machines with no owner' -Rows $noOwner `
        -Props 'Hostname', 'OS', 'MemoryGB', 'FreeDiskGB', 'UptimeDays', 'Source')
    (ConvertTo-Section -Title 'Flagged rows' -Rows $flaggedRows `
        -Props 'EmployeeId', 'FullName', 'Department', 'Hostname', 'HireDate', 'Issue')
    (ConvertTo-Section -Title 'Duplicates removed' -Rows $duplicates `
        -Props 'EmployeeId', 'FullName', 'Line', 'DuplicateOf')
) -join "`n"

$generated = Get-Date -Format 'yyyy-MM-dd HH:mm'
$liveName  = [System.Net.WebUtility]::HtmlEncode($liveValues.Hostname)
$page = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Fleet report</title>
<style>
  body  { font-family: Segoe UI, Arial, sans-serif; margin: 2em; color: #222; }
  h1    { margin-bottom: 0.2em; }
  h2    { border-bottom: 2px solid #8a6d3b; padding-bottom: 0.2em; margin-top: 1.6em; }
  h3    { margin-top: 1.2em; }
  table { border-collapse: collapse; margin: 0.5em 0 1em; font-size: 0.9em; }
  th, td { border: 1px solid #ccc; padding: 4px 8px; text-align: left; }
  th    { background: #4a1020; color: #fff; }
  tr:nth-child(even) td { background: #f6f3ee; }
  td.flag { color: #b00020; font-weight: bold; }
  td.ok   { color: #1b7a2f; }
  .meta, .none { color: #666; }
  .check { font-weight: bold; }
</style>
</head>
<body>
<h1>Fleet report</h1>
<p class="meta">Generated $generated. Live data from <b>$liveName</b>; all other machines from inventory.csv.</p>
$body
</body>
</html>
"@
Set-Content -LiteralPath $HtmlOut -Value $page -Encoding utf8

# ---------------------------------------------------------------------------
# Console summary - copy these numbers into the README
# ---------------------------------------------------------------------------
Write-Host ''
Write-Host "Rows in            : $rowsIn"
Write-Host "Duplicates removed : $dupCount"
Write-Host "Rows flagged       : $($flaggedRows.Count)"
Write-Host "Rows OK            : $okCount"
Write-Host $checkText -ForegroundColor $(if ($checkOk) { 'Green' } else { 'Red' })
Write-Host "Needs attention    : $($attention.Count) machine(s)"
Write-Host "No owner           : $($noOwner.Count) machine(s)"
if ($inventorySkipped) { Write-Host "Inventory rows without hostname skipped: $inventorySkipped" -ForegroundColor Yellow }
Write-Host ''
Write-Host "Wrote $CsvOut"
Write-Host "Wrote $HtmlOut"
