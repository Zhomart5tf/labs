\# Lab 9 — The help-system scavenger hunt



\## Q1

\*\*Answer:\*\* Stop-Service, -Force

\*\*Path:\*\* `Get-Command \\\*service\\\*` → `Get-Help Stop-Service -Examples` → `Get-Help Stop-Service -Parameter Force`

\## Q2

\*\*Answer:\*\* Get-Command -Noun Process

\*\*Path:\*\* `Get-Help Get-Command` → `Get-Help Get-Command -Parameter Noun` → `Get-Command -Noun Process`

\## Q3

\*\*Answer:\*\* -Recurse ішкі папкаларға кіреді, -Depth неше деңгейге кіретінін шектейді

\*\*Path:\*\* `Get-Help Get-ChildItem -Examples` → `Get-Help Get-ChildItem -Parameter Recurse` → `Get-Help Get-ChildItem -Parameter Depth`

\## Q4

\*\*Answer:\*\* Get-ChildItem -Hidden

\*\*Path:\*\* `Get-Help Get-ChildItem -Examples` → `Get-Help Get-ChildItem -Parameter Hidden` → `Get-Help Get-ChildItem -Parameter Force` → `Get-ChildItem -Hidden`

\## Q5

\*Answer:\* ? is an alias for Where-Object, % is an alias for ForEach-Object, and sort is an alias for Sort-Object.

\*Path:\* Get-Command \*alias\* -> Get-Help Get-Alias -Examples -> Get-Alias ?, %, sort



\## Q6

\*Answer:\* Get-Content with the -Tail 10 parameter shows only the last 10 lines of a text file.

\*Path:\* Get-Command \*content\* -> Get-Help Get-Content -Examples -> Get-Help Get-Content -Parameter Tail



\## Q7

\*Answer:\* about\_Comparison\_Operators explains comparison operators, and -ceq tests equality case-sensitively.

\*Path:\* Get-Help about\_\* -> Get-Help about\_Comparison\* -> Get-Help about\_Comparison\_Operators



\## Q8

\*Answer:\* WorkingSet (or WS / WorkingSet64) holds the physical memory a process is using. Found by inspecting the properties of the System.Diagnostics.Process object returned by Get-Process.

\*Path:\* Get-Command \*process\* -> Get-Process | Get-Member -> Get-Process | Get-Member -MemberType Properties



\## Q9

\*Answer:\* Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 Name, CPU

\*Path:\* Get-Help Sort-Object -Examples -> Get-Help Select-Object -Parameter First, Property -> Get-Process | Get-Member



\## Q10

\*Answer:\* Test-NetConnection checks whether a TCP port on another host is open, and -Port specifies the TCP port number.

\*Path:\* Get-Command \*connection\* -> Get-Help Test-NetConnection -Examples -> Get-Help Test-NetConnection -Parameter Port



\## Q11

\*Answer:\* Import-Csv reads a CSV file into objects, and -Delimiter ';' allows reading a file separated by semicolons.

\*Path:\* Get-Command \*csv\* -> Get-Help Import-Csv -Examples -> Get-Help Import-Csv -Parameter Delimiter



\## Q12

\*\*Answer:\*\* On this machine, the current execution policy is `Undefined` for every scope (`MachinePolicy`, `UserPolicy`, `Process`, `CurrentUser`, and `LocalMachine`), as verified via `Get-ExecutionPolicy -List`. The `about\\\_Execution\\\_Policies` topic explains all the scopes.

\*\*Path:\*\* `Get-Command \\\*execution\\\*` -> `Get-Help Get-ExecutionPolicy -Examples` -> `Get-ExecutionPolicy -List` -> `Get-Help about\\\_Execution\\\_Policies`

\## Q14

\*Answer:\* Get-Date returns a System.DateTime object, and calling .AddDays(30) on it gives the date 30 days from now.

\*Path:\* Get-Help Get-Date -> Get-Date | Get-Member -> Get-Date | Get-Member -MemberType Method



\## Q15

\*Answer:\* The -WhatIf common parameter shows what a cmdlet would do without actually executing it, and it is documented in about\_CommonParameters.

\*Path:\* Get-Help about\_Common\* -> Get-Help about\_CommonParameters -> Get-Help Stop-Service -Parameter WhatIf



\## CMD Comparison



\### 1. Q3 — Listing files in subfolders and limiting recursion depth

\* \*CMD Command:\* dir /s (lists files in the specified directory and all subdirectories). However, CMD has \*no built-in equivalent\* in dir to limit recursion depth (like -Depth).

\* \*Path:\* help -> help dir -> dir /?

\* \*How it was established:\* Running dir /? prints a single compact screen of single-letter switches (/A, /B, /C, /D, /L, /N, /O, /P, /Q, /R, /S, /T, /W, /X, /4). While /S specifies displaying files in the specified directory and all subdirectories, none of the documented switches accept a numeric depth level or mention limiting directory traversal depth.



\### 2. Q6 — Showing only the last 10 lines of a text file

\* \*CMD Command:\* CMD has \*no direct built-in command\* equivalent to Get-Content -Tail 10 (commands like more and findstr cannot cleanly slice the last N lines without knowing the total line count first).

\* \*Path:\* help -> more /? -> findstr /?

\* \*How it was established:\* Checking help lists all standard CMD utilities. Inspecting more /? shows it can skip the first n lines using +n, but provides no switch to start from the end of a file. Inspecting findstr /? shows pattern-matching switches only, confirming no built-in tail functionality exists in CMD's native toolset.



\### 3. Q10 — Checking whether a TCP port on another host is open

\* \*CMD Command:\* CMD has \*no built-in command\* for active outbound TCP port probing in its native help system (unless optional Windows features like telnet are separately enabled; netstat only displays active local connections and listening ports).

\* \*Path:\* help -> netstat /? -> telnet /?

\* \*How it was established:\* Looking through help shows network utilities like netstat, ping, and tracert. ping /? and tracert /? only cover ICMP echo/routing without port parameters, and netstat /? documents flags for viewing existing protocol statistics and local ports (-a, -n, -o, -p), with no option to test if a remote host's TCP port is open.



\---



\## Closing Reflection



CMD was significantly harder to extract answers from than PowerShell 7 because its built-in help (help and /?) consists of terse, single-screen summaries of single-letter flags with almost no conceptual explanations or real-world examples, and its commands output plain unstructured text rather than inspectable objects. For example, in \*Q3, Get-Help Get-ChildItem -Full clearly documented every parameter with multi-sentence descriptions and runnable examples, whereas dir /? in CMD gave only a brief list of switches where I could verify /S for recursion but had to deduce the absence of a -Depth equivalent purely because no depth-related flag appeared on the screen. Similarly, in \*\*Q6\* and \*Q10\*, PowerShell's verb-noun discovery (Get-Command \*content\*, Get-Command \*connection\*) and Get-Help -Parameter pointed directly to -Tail and -Port, while in CMD I hit dead ends checking more /?, findstr /?, and netstat /? because there is no way to search across parameter descriptions or inspect return object properties like Get-Member does in PowerShell.

