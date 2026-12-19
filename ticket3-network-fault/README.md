# Ticket 3 — The intern cannot see the shared folder

## 1. What was asked

```
From: Madina S. (Accounts)
Subject: internet not working on the new machines

The intern cannot open the shared folder and says the internet is
broken. I checked on my machine and everything is fine. Both new
computers have the problem. It was working on Friday. Please fix
today, we have reporting.
```

## 2. What was actually needed

- **The subject line is a guess, not a diagnosis.** The real symptom is "cannot open the shared folder"; "the internet is broken" is the intern's interpretation. The job is to find which layer fails: the computer's own address, the gateway, the connection to the outside, or name lookup. One of these can fail while the others work.
- **Madina's machine works**, so the network, the gateway and any server are fine. The fault is on the new machines themselves.
- **"It was working on Friday"** means a setting changed since then. So the fix is to find the changed setting and put it back, not to add a workaround.
- **"Both new computers"** does not mean one cause. I treated each machine separately, and they turned out to have different faults.
- **"Please fix today"** — but the fix also has to survive a restart, or the ticket comes back tomorrow. So I checked both machines again after a reboot.
- **What I would have asked Madina:** the exact path of the shared folder (a name like `\\fileserver\reports`, or an IP address?), the exact error message, and whether anyone set up or updated the new machines over the weekend. With no answer, I assumed the folder is reached by name over the same local network, so a working machine needs an address, a gateway, and working name lookup.
- **How this was run:** no pre-broken VMs were provided (confirmed with the instructor), so I used my own Windows and Ubuntu VMs in VMware. Before each fault I took a snapshot `clean-before-fault`, recorded the healthy state, and then broke one setting myself on purpose:
  - Windows: DNS server set by hand to a non-existent address — `netsh interface ip set dns name="Ethernet0" static 10.10.10.10`
  - Linux: IPv4 DHCP switched off in netplan — `sudo sed -i 's/dhcp4: true/dhcp4: false/' /etc/netplan/00-installer-config.yaml`
- **Limitation:** my setup has no file server, so the shared folder itself could not be opened. I tested everything a shared folder depends on: the gateway, the internet by IP, and names (`google.com`).

## 3. What I did

Full four-column tables: `transcript-windows.md` and `transcript-linux.md`.

### Windows (CMD)

1. Reproduced the symptom. The name failed:
   ```
   ping google.com
   ```
   → "could not find host google.com".
2. Split "no connection" from "no names" by pinging an IP address:
   ```
   ping 8.8.8.8
   ```
   → 4/4 replies. The connection works, so I moved to name lookup instead of checking cables or the gateway.
3. Asked DNS directly:
   ```
   nslookup google.com
   ```
   → timed out, and the server used was `10.10.10.10`, not the gateway `192.168.134.2` seen in the healthy state.
4. Checked where that address came from:
   ```
   netsh interface ip show dns "Ethernet0"
   ```
   → "Statically Configured DNS Servers: 10.10.10.10". The DNS server was typed in by hand. This is the cause.
5. Proved it before changing anything, by asking the correct server directly:
   ```
   nslookup google.com 192.168.134.2
   ```
   → answered. The network is fine and only the setting is wrong.
6. Fixed it in an Administrator CMD and cleared the cache:
   ```
   netsh interface ip set dns name="Ethernet0" dhcp
   ipconfig /flushdns
   ```
7. Verified: `ping google.com` → 4/4. Rebooted (`shutdown /r /t 0`) and verified again → 4/4. `netsh` saves the setting permanently.

### Linux (bash)

1. Reproduced the symptom:
   ```
   ping -c 4 google.com
   ```
   → "Temporary failure in name resolution". The message points at DNS, but I checked the lower layers first, because without an address nothing above can work.
2. Checked the address:
   ```
   ip a
   ```
   → `ens33` is UP, but there is no IPv4 `inet` line at all. The interface works, but the machine has no address.
3. Checked routes: `ip route` → empty. Gateway: `ping 192.168.134.2` → "Network is unreachable". All of this follows from the missing address. (Three earlier attempts at the gateway ping failed with "invalid argument" because I typed `-c` without the count. These are kept in the transcript.)
4. Looked at the permanent configuration:
   ```
   sudo cat /etc/netplan/00-installer-config.yaml
   ```
   → `dhcp4: false`. The machine never asks for an address. This is the cause.
5. Fixed the file and applied it:
   ```
   sudo sed -i 's/dhcp4: false/dhcp4: true/' /etc/netplan/00-installer-config.yaml
   sudo netplan apply
   ```
6. Dead end: `ip a` straight after the apply still showed no address. I checked the file again (it said `dhcp4: true`), waited 10 seconds (`sleep 10`), and the address `192.168.134.129/24` appeared. DHCP only needed a few seconds.
7. Verified: `ip route` shows `default via 192.168.134.2`, and `ping -c 4 google.com` → 4/4. Rebooted (`sudo reboot`) and verified again → 4/4. The fix is in the netplan file, so it survives a restart.

### Which shell made the search easier, and why

_To be written in my own words._

## 4. Evidence

- [`evidence/windows-session.txt`](evidence/windows-session.txt) — raw CMD output of every Windows command, in order: healthy state, fault injection, diagnosis, fix, reboot check.
- [`evidence/linux-01-baseline-os-release-ip-a.jpg`](evidence/linux-01-baseline-os-release-ip-a.jpg) — healthy Linux: Ubuntu 26.04.1, `ens33` has 192.168.134.129/24 from DHCP.
- [`evidence/linux-02-baseline-route-ping.jpg`](evidence/linux-02-baseline-route-ping.jpg) — healthy Linux: default route present, internet and DNS work.
- [`evidence/linux-03-baseline-gateway-netplan.jpg`](evidence/linux-03-baseline-gateway-netplan.jpg) — healthy Linux: gateway answers; netplan file has `dhcp4: true`.
- [`evidence/linux-04-fault-injected.jpg`](evidence/linux-04-fault-injected.jpg) — the fault being created: netplan file changed to `dhcp4: false`.
- [`evidence/linux-05-diag-ping-google.jpg`](evidence/linux-05-diag-ping-google.jpg) — symptom: "Temporary failure in name resolution".
- [`evidence/linux-06-diag-ip-a.jpg`](evidence/linux-06-diag-ip-a.jpg) — the interface is UP but has no IPv4 address.
- [`evidence/linux-07-diag-ip-route.jpg`](evidence/linux-07-diag-ip-route.jpg) — the routing table is empty.
- [`evidence/linux-08-diag-netplan.jpg`](evidence/linux-08-diag-netplan.jpg) — the cause: `dhcp4: false` in netplan.
- [`evidence/linux-09-diag-unreachable-fix-attempt.jpg`](evidence/linux-09-diag-unreachable-fix-attempt.jpg) — gateway "Network is unreachable"; fix applied; address not back yet (the dead end).
- [`evidence/linux-10-diag-address-back.jpg`](evidence/linux-10-diag-address-back.jpg) — file shows `dhcp4: true`; after 10 seconds the address is back.
- [`evidence/linux-11-diag-fixed.jpg`](evidence/linux-11-diag-fixed.jpg) — default route back, `google.com` answers.
- [`evidence/linux-12-after-reboot.jpg`](evidence/linux-12-after-reboot.jpg) — after reboot: address assigned at boot, `google.com` still answers.

## 5. What I would do differently

- **Type commands in full instead of pressing ↑.** I sent `ping -c` without the count three times on Linux, because I kept recalling the same wrong command from history.
- **Wait a few seconds after `netplan apply` before concluding anything.** I nearly decided the fix had failed when DHCP simply had not answered yet.
- **Record the Linux session to a file from the start** (`script -a session.txt`) instead of photographing the screen. Photos are hard to read and cannot be searched.
- **Have someone else create the fault.** Because I broke the machines myself, I already knew the answer. A groupmate breaking my VM without telling me would make the search, and its dead ends, real.
- **Side observation, not investigated:** after the first Linux reboot the hostname shows `localhost` instead of `lab1`. I first guessed it came from DHCP, but it stayed `localhost` after the fix, so the guess was wrong and it is a separate issue.
