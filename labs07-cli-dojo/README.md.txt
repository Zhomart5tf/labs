# Lab 7 — CLI dojo

| # | Challenge | Command | Time |
|---|-----------|---------|------|
| 1 | Print the full path of the directory you are in. | `cd` | 21:37 |
| 2 | Show the name of this computer and the account you are logged in as. | `hostname & whoami` | 21:40 |
| 3 | With one command, create C:\dojo\logs\old and C:\dojo\backup. | `mkdir C:\dojo\logs\old C:\dojo\backup` | 21:44 |
| 4 | With one line, create C:\dojo\notes.txt containing "dojo started" on the first line and the current time on the second. | `(echo dojo started& echo %time%) > C:\dojo\notes.txt` | 21:47 |
| 5 | Show the full path of the ping program that runs when you type ping. | `where ping` | 21:55 |
| 6 | Show your IPv4 address, default gateway and DNS servers and no other lines of ipconfig's output. | `ipconfig \| findstr /c:"IPv4" /c:"Gateway" /c:"DNS Servers"` | 21:58 |
| 7 | Save the list of running processes to C:\dojo\procs.txt, then print how many lines the file has. | `tasklist > C:\dojo\procs.txt` then `type C:\dojo\procs.txt \| find /c /v ""` | 22:03 |
| 8 | Start Notepad from the shell, find its PID, and end it by PID. | `start notepad`, `tasklist \| findstr /i notepad`, `taskkill /pid 2900` | 22:07 |
| 9 | Print only the ERROR lines of app.log. | `findstr ERROR C:\dojo\logs\app.log` | 22:10 |
| 10 | Print how many lines of app.log are not INFO lines. A number, not the lines. | `findstr /v "INFO" C:\dojo\logs\app.log \| find /c /v ""` | 22:43 |
| 11 | Copy app.log into C:\dojo\backup, then show the size of both copies with one dir command. | `copy /y C:\dojo\logs\app.log C:\dojo\backup` then `dir C:\dojo\logs\app.log C:\dojo\backup\app.log` | 22:45 |
| 12 | Run dir C:\nothing-here so that nothing appears on screen and the error message ends up in C:\dojo\errors.txt. | `dir C:\nothing-here >nul 2>C:\dojo\errors.txt` | 22:47 |
| 13 | In one line: ping your gateway once and print "gateway OK" if it answers, otherwise "gateway DOWN". Nothing else on screen. | `ping -n 1 192.168.134.2 \| find "TTL=" >nul && echo gateway OK \|\| echo gateway DOWN` | 22:51 |
| 14 | Print every line of app.log that mentions user1, case-insensitive, with line numbers. Explain why there is more than one. | `findstr /i /n "user1" C:\dojo\logs\app.log` | 22:52 |
| 15 | Print scores.txt sorted from the highest score to the lowest. | `sort /r C:\dojo\scores.txt` | 22:54 |
| 16 | List only the processes using more than 50 MB of memory. | `tasklist /fi "memusage gt 51200"` | 22:55 |
| 17 | Find which process is listening on TCP port 135. Give its name, not just its PID. | `netstat -ano \| findstr ":135 " \| findstr LISTENING` then `tasklist /svc /fi "pid eq 2900"` | 22:58 |
| 18 | Make the name dojo.test resolve to 127.0.0.1 on this machine, prove it with ping, then undo the change and prove that too. | `(echo.& echo 127.0.0.1 dojo.test) >> C:\Windows\System32\drivers\etc\hosts`, `ping -n 1 dojo.test`, `findstr /v "dojo.test" C:\Windows\System32\drivers\etc\hosts > %TEMP%\hosts.tmp`, `copy /y %TEMP%\hosts.tmp C:\Windows\System32\drivers\etc\hosts`, `ping -n 1 dojo.test` | 23:03 |
| 19 | List every file (not directory) under C:\dojo, including subfolders, with its path and its size in bytes. | `for /r C:\dojo %f in (*) do @echo %f %~zf` | 23:05 |
| 20 | Mirror C:\dojo\logs to C:\dojo\backup\logs with a log file at C:\dojo\robocopy.log. Add a file, mirror; delete it, mirror; mirror once more. Print the exit code after each run and explain each one. | `robocopy C:\dojo\logs C:\dojo\backup\logs /MIR /LOG+:C:\dojo\robocopy.log` then `echo %errorlevel%` | 23:09 |

## Notes

**#14:** There is more than one line because `user1` is also a substring of `user10` to `user19`. In total 13 lines match: INFO user1, INFO user10 to user19 (10 lines), ERROR user1 and WARN user1.

**#20:** Exit codes
- 1st run: 1, files were copied.
- 2nd run (new file added): 1, the new file was copied.
- 3rd run (file deleted): 2, the extra file in the destination was removed.
- 4th run: 0, nothing changed, nothing to copy.