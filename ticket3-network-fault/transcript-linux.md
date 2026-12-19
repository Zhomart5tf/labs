# Transcript — Linux VM (bash)

Machine: my own Ubuntu 26.04.1 LTS VM in VMware (NAT network 192.168.134.0/24, interface `ens33`). Shell: bash only. Photos of the screen are in `evidence/` (`linux-*.jpg`).

## 1. Baseline — before the fault

| Command | Expected | Got | Concluded |
|---|---|---|---|
| cat /etc/os-release | which Linux this is | Ubuntu 26.04.1 LTS | network is configured with netplan |
| ip a | interface UP with an address in 192.168.134.x | ens33 UP, 192.168.134.129/24, dynamic | interface is up and DHCP answered |
| ip route | default via 192.168.134.2 | default via 192.168.134.2 dev ens33 proto dhcp | default route exists, received from DHCP |
| ping -c 192.168.134.2 | reply from the gateway | "invalid argument" | my typo: forgot the count after -c; re-run below |
| ping -c 4 8.8.8.8 | reply | 4/4 replies, ~204 ms | traffic leaves the gateway; routing is fine |
| ping -c 4 192.168.134.2 | reply from the gateway | 4/4 replies, ~0.24 ms | gateway reachable; local network is fine |
| ping -c 4 google.com | reply | 142.251.20.101, 4/4 replies | DNS works; the machine is healthy before the fault |
| ls /etc/netplan + sudo cat /etc/netplan/*.yaml | the netplan config for ens33 | 00-installer-config.yaml: ens33, dhcp4: true, dhcp6: true | the address comes from DHCP; this file is where a permanent change would live |

## 2. Fault injected (details in README)

A snapshot `clean-before-fault` was taken first. Then DHCP for IPv4 was switched off in netplan, so the interface gets no IPv4 address:

```
sudo cp /etc/netplan/00-installer-config.yaml ~/netplan-backup.yaml
sudo sed -i 's/dhcp4: true/dhcp4: false/' /etc/netplan/00-installer-config.yaml
sudo netplan apply
sudo cat /etc/netplan/00-installer-config.yaml   # now shows dhcp4: false
```

## 3. Diagnosis

After `sudo reboot` the prompt changed from `zhoma@lab1` to `zhoma@localhost`.

| Command | Expected | Got | Concluded |
|---|---|---|---|
| ping -c 4 google.com | reply | "Temporary failure in name resolution" | symptom reproduced. The message talks about DNS, but I check the lower layers first |
| ip a | ens33 UP with inet 192.168.134.x | ens33 UP, but no IPv4 (inet) line, only IPv6 link-local fe80:: | the cable/interface is fine (UP, LOWER_UP), but the machine has no IPv4 address — DHCP did not give one |
| ip route | default via 192.168.134.2 | empty — no routes at all | no address means no routes, not even the local 192.168.134.0/24 network |
| ping -c 192.168.134.2 | reply or "Network is unreachable" | "invalid argument" | my typo again: forgot the 4 after -c; re-run below |
| ping -c 192.168.134.2 | reply or "Network is unreachable" | "invalid argument" | same typo a third time (forgot the 4); dead end, re-run without -c below |
| sudo cat /etc/netplan/00-installer-config.yaml | ens33 with dhcp4: true | dhcp4: false | the actual cause: DHCP for IPv4 is switched off, so the interface never asks for an address |
| ping 192.168.134.2 | "Network is unreachable" | "connect: Network is unreachable" | confirmed: with no address the machine cannot reach even its own gateway |
| sudo sed -i 's/dhcp4: false/dhcp4: true/' … + sudo netplan apply | no errors | no output, no errors | fix applied to the file |
| ip a | inet 192.168.134.x is back | still no IPv4, only fe80:: | not fixed yet — either DHCP needs a few seconds, or the change did not apply |
| sudo cat /etc/netplan/00-installer-config.yaml | dhcp4: true | dhcp4: true | the file change did apply, so the empty ip a above was only timing |
| sleep 10, then ip a | inet 192.168.134.x | inet 192.168.134.129/24 dynamic ens33 | DHCP just needed a few seconds; the address is back |
| ip route | default via 192.168.134.2 | default via 192.168.134.2 dev ens33 proto dhcp | the default route came back together with the address |
| ping -c 4 google.com | reply | 142.251.13.100, 4/4 replies | fixed: names resolve and traffic reaches the internet |
| sudo reboot | VM restarts | restarted; login banner shows "IPv4 address for ens33: 192.168.134.129" | the address comes back on its own at boot |
| ping -c 4 google.com | reply after reboot | 142.251.14.113, 4/4 replies | the fix survives a reboot, because it is in the netplan file, not a temporary command |
| (prompt after reboot) | back to `zhoma@lab1` — I guessed the hostname also came from DHCP | still `zhoma@localhost` | dead end: my guess was wrong, the hostname change is not caused by this fault. Left as a separate observation |
