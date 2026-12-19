# Lab 10 — Fleet report pipeline

<!-- Keep the rest of your usual README template; these three sections go near the top. -->

## How to run it

Needs **PowerShell 7** (`$PSVersionTable.PSVersion` must be 7.x). Works on Windows
(uses `Get-CimInstance`) and on Linux/macOS (uses `[Environment]`, `free`/`sysctl`, `Get-PSDrive`).

```powershell
PS> cd $HOME
PS> & '<your repo>\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
PS> Get-ChildItem '<your repo>\labs\lab10-pipeline\output'   # fleet-clean.csv, fleet-report.html
```

All paths are built from `$PSScriptRoot`, so the script can be run from any folder.
Inputs: `input/staff.csv` (row E1001 has my hostname instead of `CHANGE-ME`) and `input/inventory.csv`.
Outputs: `output/fleet-clean.csv` and `output/fleet-report.html`.

## What was wrong with the input

Found with commands that change nothing (`$s = Import-Csv .\input\staff.csv`):

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Same EmployeeId twice (also differing only in case/spaces) | `$s \| Group-Object { $_.EmployeeId.Trim().ToUpper() } \| Where-Object Count -gt 1` | ? | keeps the first, counts and lists the rest |
| Department spelled ? ways | `$s \| Group-Object Department -CaseSensitive` | ? | maps to IT/Finance/HR/Sales/Logistics with a lookup table; unknown spelling → flagged |
| Spaces around values | `$s \| Where-Object { $_.FullName -ne $_.FullName.Trim() }` (same for other columns) | ? | trims everything |
| E-mail in capitals | `$s \| Where-Object Email -cmatch '[A-Z]'` | ? | lower-cases e-mail |
| Empty required field | `$s \| Where-Object { [string]::IsNullOrWhiteSpace($_.HireDate) }` (per column) | ? | flagged (`empty <column>`) |
| Date in another format | `$s \| Where-Object HireDate -notmatch '^\d{4}-\d{2}-\d{2}$'` | ? | `dd.MM.yyyy` → `yyyy-MM-dd`; anything else flagged |
| Person whose machine did not report | script join on Hostname | ? | flagged (`no machine report`) |

<!-- Replace every ? with your own numbers and list the actual bad values you saw. -->

## Rows

| | Count |
|---|---|
| Rows in | ? |
| Duplicates removed | ? |
| Rows flagged | ? |
| Rows OK | ? |

Check: `in = OK + flagged + duplicates` → ? = ? + ? + ? ✔ (the script prints this at the end).

## What did not work the first time

<!-- Write your own: the real errors you hit and how you fixed them. -->
