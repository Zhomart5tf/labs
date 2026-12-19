# Lab 10 — Fleet report pipeline

## How to run it

Needs **PowerShell 7** (tested on PowerShell 7.7.1, Windows). It does not work in Windows PowerShell 5.1.
Run it from any folder by its full path:

```powershell
& '<repo>\labs\lab10-pipeline\scripts\Get-FleetReport.ps1'
```

Every path inside the script is built from `$PSScriptRoot`, so the current folder does not matter.

- Inputs: `input/staff.csv` (row E1001 has my hostname instead of `CHANGE-ME`) and `input/inventory.csv`
- Outputs: `output/fleet-clean.csv` and `output/fleet-report.html`
- On Windows the live data comes from `Get-CimInstance`; on Linux/macOS from `[Environment]`, `free`/`sysctl` and `Get-PSDrive`.

## What was wrong with the input

Found with commands that change nothing, after `$s = Import-Csv .\input\staff.csv` (25 rows):

| Problem | How I found it | Rows | What the script does |
|---|---|---|---|
| Same EmployeeId twice (E1007, E1015) | `$s \| Group-Object { $_.EmployeeId.Trim().ToUpper() } \| Where-Object Count -gt 1` | 2 | keeps the first, removes the second and lists it in the report |
| Department spelled several ways: `it`, `I.T.`, `Information Technology`, `finance `, `FIN`, `Human Resources`, `sales ` | `$s \| Group-Object Department -CaseSensitive` | 8 | maps to IT / Finance / HR / Sales / Logistics with a lookup table; a spelling not in the table is flagged |
| Spaces around values (1 in FullName, 2 in Department) | `$s \| Where-Object { $_.FullName -ne $_.FullName.Trim() }` (for each column) | 3 | trims every value |
| E-mail with capitals | `$s \| Where-Object Email -cmatch '[A-Z]'` | 0 | none found in this file; the script lower-cases e-mail anyway |
| Empty EmployeeId | `$s \| Where-Object { [string]::IsNullOrWhiteSpace($_.EmployeeId) }` | 1 | flagged |
| Empty Department | same command, for Department | 1 | flagged |
| Empty Hostname | same command, for Hostname | 2 | flagged — there is no machine to join |
| Date as `dd.MM.yyyy` (E1003, E1009, E1020) | `$s \| Where-Object HireDate -notmatch '^\d{4}-\d{2}-\d{2}$'` | 3 | repaired to `yyyy-MM-dd` with `TryParseExact` |
| Ambiguous date `03/04/2023` (E1011) | same command | 1 | flagged — it could be 3 April or 4 March |
| Person whose machine did not report | join on Hostname in the script | 3 | flagged `no machine report`, not dropped |

## Rows

| | Count |
|---|---|
| Rows in | 25 |
| Duplicates removed | 2 |
| Rows flagged | 7 |
| Rows OK | 16 |

Check: `in = OK + flagged + duplicates` → **25 = 16 + 7 + 2** ✔

The flag reasons in the table above add up to 8, but only 7 rows are flagged, because one row has two
reasons. A row can have more than one reason; they are joined with `;` in the `Issue` column.

The report also shows 7 machines that need attention (less than 10 GB free or more than 30 days of
uptime) and 3 machines in the inventory that have no owner in the staff list.

## What did not work the first time

- I was in Windows PowerShell 5.1, not PowerShell 7. I started `pwsh` and checked
  `$PSVersionTable.PSVersion` (7.7.1).
- `cd` failed because I used a wrong path. I found the folder with
  `Get-ChildItem $HOME -Directory -Recurse -Filter lab10-pipeline`.
- Opening `.\input\staff.csv` in Notepad failed with "path not found", because PowerShell was not in
  the lab folder. Fixed by `cd` into `lab10-pipeline` first.
- The script did not start: *running scripts is disabled on this system*. Fixed with
  `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` and `Unblock-File .\scripts\Get-FleetReport.ps1`.
