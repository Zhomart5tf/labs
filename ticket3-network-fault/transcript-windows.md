# Transcript — Windows VM (CMD)

Machine: my own Windows VM in VMware (NAT network 192.168.134.0/24, adapter `Ethernet0`).
Shell: CMD only. Raw output of every command is in `evidence/windows-session.txt`.

## 1. Baseline — before the fault

| Command | Expected | Got | Concluded |
|---|---|---|---|
| ipconfig | an IPv4 address, mask and gateway | 192.168.134.132/24, gateway 192.168.134.2 | adapter is up and has an address |
| ping 192.168.134.2 | reply from the gateway | 4/4 replies, <1 ms | gateway reachable; local network is fine |
| ping 8.8.8.8 | reply | 4/4 replies, ~200 ms | traffic leaves the gateway; routing is fine |
| nslookup google.com | an IP address for google.com | 142.251.13.138 via DNS server 192.168.134.2 | DNS works; the machine is healthy before the fault |

## 2. Fault injected (details in README)

A snapshot `clean-before-fault` was taken first. Then the DNS server was set by hand to an address that does not exist:

```
netsh interface ip set dns name="Ethernet0" static 10.10.10.10
ipconfig /flushdns
```

The first attempt did not apply: I ran it in a normal CMD (`C:\Users\student>`), and `netsh interface ip show dns "Ethernet0"` still showed DNS from DHCP (192.168.134.2). My first `ipconfig /flushdns` was also mistyped and only printed the help text. In an Administrator CMD (`C:\Windows\System32>`) both commands worked and `show dns` showed `Statically Configured DNS Servers: 10.10.10.10`.

## 3. Diagnosis

| Command | Expected | Got | Concluded |
|---|---|---|---|
| ping google.com | reply from google.com | "could not find host google.com" | symptom reproduced; the name cannot be resolved. DNS, or no connection at all? |
| ping 8.8.8.8 | reply | 4/4 replies, ~137 ms | connection and routing work; only names fail, so the fault points to DNS |
| nslookup google.com | an IP address from DNS server 192.168.134.2 | "DNS request timed out", server 10.10.10.10 | the machine asks the wrong DNS server (10.10.10.10), which does not answer |
| netsh interface ip show dns "Ethernet0" | DNS from DHCP: 192.168.134.2 | statically configured DNS: 10.10.10.10 | the DNS server was set by hand to a wrong address; this is the cause |
| nslookup google.com 192.168.134.2 | an answer from the correct server | 142.251.14.139 | the right DNS server works; only the setting is wrong. Confirmed |
| netsh interface ip set dns name="Ethernet0" dhcp + ipconfig /flushdns | DNS goes back to automatic | no errors, cache flushed | fix applied |
| netsh interface ip show dns "Ethernet0" | DNS through DHCP: 192.168.134.2 | DNS through DHCP: 192.168.134.2 | the setting is back to normal |
| ping google.com | reply | 142.251.14.139, 4/4 replies | fixed: names resolve again |
| shutdown /r /t 0 | VM restarts | restarted | — |
| ping google.com | reply after reboot | 142.251.20.102, 4/4 replies | the fix survives a reboot (netsh saves the setting permanently) |
