# SOP-INC-002: Suspected compromise (the first 30 minutes)

| | |
|---|---|
| **Applies to** | Any lab host |
| **Status** | Draft |
| **Approval** | Isolating a host is allowed immediately. Everything after that needs approval |

## TL;DR

Don't panic, don't power it off, don't "clean it up." Start a timeline, cut the host off the network, save evidence off the machine, rotate credentials from a clean machine. Fixing comes last.

## Why this exists

The instinct is to reboot or wipe. That destroys the evidence of how someone got in and whether they spread. The first half hour decides whether you ever find out.

## When to use it

- A SIEM alert for something unexpected: a new admin account, a new service or scheduled task, a persistence change, a burst of failed logons.
- One of the workstation watch scripts fires (persistence or failed-logon watcher).
- A host acting strange: unknown processes, outbound connections you didn't make, files changed that you didn't change.

## Steps

### 1. Start a timeline (minute 0)

On a **different, trusted** machine: time noticed, what you saw, which alert and rule ID, which host. Keep adding to it as you go.

### 2. Don't touch the suspect host yet

No reboot, no shutdown, no deleting files, no installing tools. Memory and running processes are evidence.

### 3. Isolate it

Use the gentlest option that actually cuts it off:

- **VM on the hypervisor:** take the virtual NIC link down. **Run on:** hypervisor · bash

  ```bash
  qm config <VMID> | grep ^net0          # copy the current line
  qm set <VMID> --net0 <same settings>,link_down=1
  ```

- **Physical host:** unplug the cable and turn off Wi-Fi.
- **Not** by shutting it down.

### 4. Capture state

**Windows:** the profile's `snap incident` collects processes, connections, services, scheduled tasks, autoruns and recent logons into a zip.

**Linux:** **Run on:** suspect host · bash

```bash
date; who; last -n 20; ps auxf; ss -tupan; systemctl list-units --type=service --state=running
```

Get the output **off** the host (USB, or captured over a console session).

**VM:** snapshot **with RAM** so memory is frozen for later analysis.

### 5. Pull the SIEM view

Filter the dashboard by that agent, last 24 hours, and export it. Then look for the same alerts on **other** agents. That answers "did it spread?"

### 6. Rotate credentials from a clean machine

Every password, key and token that touched the suspect host gets changed from a trusted workstation, never from the suspect. Approval needed.

### 7. Decide what's next (approval needed)

Investigate further, restore a known-good snapshot, or rebuild. When you can't be sure what changed, rebuilding beats cleaning.

### 8. Write it up

Timeline, cause if found, what was fixed, what changes so it doesn't happen again. Open a ticket in the ITSM system and log it.

## Check it worked

The host can't be reached from the LAN, the evidence is saved somewhere else, credentials are rotated, and no other host shows the same alerts.

## If it breaks

| What you see | What it means | What to do |
|---|---|---|
| Same alert on several hosts | It's spreading, or a shared credential was used | Isolate all of them. Rotate shared credentials first |
| Alert on the hypervisor itself | Every VM is in scope | Don't let automated active response act on the hypervisor. Isolate one VM at a time |
| It was you (a script or a change) | False positive | Close it out, tune the rule (SOP-SEC-002), keep the timeline anyway |

## How to undo it

Reconnect only after the host is confirmed clean or rebuilt: `qm set <VMID> --net0 <same settings>,link_down=0`, or plug the cable back in.
