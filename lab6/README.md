# Lab 6 — Live processes and memory pressure

For this lab I looked at one process in three different tools, then ran my Linux VM out of memory on purpose to see what the kernel does, and then looked for the same kind of event on Windows.

## The process I picked

On Windows I used notepad.exe, and on Linux I started a `sleep 1000 \&` so I had something simple and stable to look at.

||Windows (notepad.exe)|Linux (sleep)|
|-|-|-|
|PID|2948|5106|
|Parent||5015|
|Memory|25,884|VmSize <16112>, VmRSS <8664>|
|Handles / FDs|934 handles|<0> file descriptors|

Screenshots are in `evidence/`: `task-manager.png`, `process-explorer.png` and `htop.png`.

## Where the tools disagreed

The first thing I noticed is that Task Manager doesn't show the parent process at all. Process Explorer does, and on Linux htop shows it in the tree view (F5) and `ps` gives it as PPID. So for the same job, one tool simply can't tell you.

Memory was the bigger mess. Task Manager calls its column "Memory (active private working set)", Process Explorer splits things into Working Set and Private Bytes, and Linux gives VIRT, RES and SHR. They all sound like "how much memory does this use", but each one counts something different, so the numbers for the same process don't line up. I couldn't just compare them side by side.

The last one is handles versus file descriptors. On Windows a handle can point to a file, but also to a registry key, a mutex or other kernel objects. A Linux file descriptor is mostly files, sockets and pipes. The counts look similar but they aren't measuring the same thing.

## Memory pressure on Linux

The full `free -h` output is in `evidence/memory-pressure.txt`. I ran it before, during and after I filled the memory with a small python3 loop that keeps allocating 100 MB at a time.

* **Before:** 1.6 GiB total, 523 MiB used, 1.0 GiB available, swap 0B.
* **During:** 461 MiB used, 1.1 GiB available, swap still 0B. 
* **After:** python3 was killed (the terminal printed `Killed`), and memory was back to 461 MiB used, 1.1 GiB available.

One thing I should be honest about: my VM had no swap enabled, so swap shows 0B in all three snapshots and there was no swap figure to watch grow. Because there was nowhere to push pages out to, the kernel went straight to killing the process once the RAM ran out.

## What the kernel logged

I pulled the OOM entry out of the kernel log with `dmesg`, and it's saved in `evidence/kernel-log-extract.txt`:

```
\[Sun Nov 22 14:36:06 2026] Out of memory: Killed process 5529 (python3) total-vm:1247540kB, anon-rss:1209856kB, file-rss:2384kB, shmem-rss:0kB, UID:1000 pgtables:2444kB oom\_score\_adj:0
```

So the kernel's OOM killer picked my python3 process (PID 5529) and killed it. It was holding about 1.2 GB of anonymous memory at that point, which is most of the 1.6 GiB the machine has.

## The same kind of event on Windows

On the Windows VM I ran `testlimit64` to eat memory and then checked the System log for a low-memory event from Resource-Exhaustion-Detector (Event ID 2004). <say what you found: paste the TimeCreated, Id and Message if one showed up, or write that no such event appeared on my VM>

It's the same class of event as the Linux OOM kill, but the behaviour is different. Linux picks a process and kills it to get memory back. Windows doesn't kill anything by itself, it logs a warning when virtual memory is running low and leans on the page file.

