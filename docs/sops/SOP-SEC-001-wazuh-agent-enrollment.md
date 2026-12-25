# SOP-SEC-001: Wazuh agent enrollment and re-enrollment

| | |
|---|---|
| **Applies to** | Any host joining the SIEM: Linux, Windows, containers |
| **Status** | Active |
| **Approval** | Yes. It installs software and opens a connection to the manager |

## TL;DR

Check the two ports, install the agent **at the manager's exact version** and hold it there, confirm it shows Active on the manager, put it in the right group. For a re-enroll, find out why it dropped before touching it.

## The basics

| Thing | Value |
|---|---|
| Manager | `siem.lab.example` (a DNS name, so a re-address doesn't strand every agent) |
| Ports | **1514/tcp** for events, **1515/tcp** for enrollment, agent to manager |
| Version rule | The agent must **not be newer** than the manager. Install the manager's version and hold the package |
| Groups | `linux-servers`, `windows-endpoints`, `hypervisor`, `domain-controllers` |
| Agent IDs | Handed out by the manager. You don't pick them |

## Before you start

- sudo or local admin on the host, and SSH to the manager for the checks.
- The manager's version: `sudo /var/ossec/bin/wazuh-control info` on the manager.
- If the host sits on a new subnet or VLAN, make sure the manager's host firewall allows 1514/1515 from it first.

## Steps

### 1. Pre-flight (read-only)

**Run on:** the new host · bash

```bash
nc -zv siem.lab.example 1514; nc -zv siem.lab.example 1515
```

**Run on:** the new host · PowerShell

```powershell
Test-NetConnection siem.lab.example -Port 1514; Test-NetConnection siem.lab.example -Port 1515
```

Both must succeed. If not, fix the network path before installing anything.

### 2a. Install: Debian, Ubuntu, Kali, Proxmox

**Run on:** the new host · bash (root)

```bash
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt-get update
WAZUH_MANAGER="siem.lab.example" WAZUH_AGENT_GROUP="linux-servers" apt-get install -y wazuh-agent=<manager-version>-1
apt-mark hold wazuh-agent
systemctl daemon-reload && systemctl enable --now wazuh-agent
```

**Why:** the repo is signed and scoped to that keyring only (`signed-by`). The environment variables write the manager address and group into the agent's config, so it enrolls itself on first start. The hold stops a routine `apt upgrade` from moving the agent past the manager. In this lab the patch script holds Wazuh packages too, as a second guard.

### 2b. Install: Windows

**Run on:** the new host · PowerShell (Admin)

```powershell
$msi = Join-Path $env:TEMP 'wazuh-agent.msi'
Invoke-WebRequest -Uri 'https://packages.wazuh.com/4.x/windows/wazuh-agent-<manager-version>-1.msi' -OutFile $msi
msiexec.exe /i $msi /q WAZUH_MANAGER="siem.lab.example" WAZUH_AGENT_GROUP="windows-endpoints"
Start-Service WazuhSvc
```

### 2c. Containers (agent in a container on a NixOS host)

Two things bite here, and both have happened:

- **Keep `client.keys` on the host and mount it into the container.** If the key only lives inside the container, every rebuild throws it away. The agent then asks to enroll again with the same name and the manager refuses: `Duplicate agent name`.
- **Fix ownership after seeding the container.** Files copied in as root leave `agentd` unable to write its PID file. `chown -R wazuh:wazuh /var/ossec` inside the container, then restart it.

A containerized agent only sees the container unless you also mount the host paths you want watched (read-only) and point its config at them.

### 3. Check on the manager

**Run on:** SIEM manager · bash

```bash
sudo /var/ossec/bin/agent_control -l
```

The new agent shows `Active`. Write down its ID.

### 4. Put it in the right group

**Run on:** SIEM manager · bash

```bash
sudo /var/ossec/bin/agent_groups -a -i <ID> -g linux-servers -q
```

Don't leave agents in `default`; group configs are how rules and file-integrity settings get targeted.

## Re-enrolling an agent that dropped off

1. **Find out why first.** On the agent: `sudo tail -n 50 /var/ossec/logs/ossec.log`. On the manager: `agent_control -i <ID>`.
2. **Wrong manager address** (common after a re-address): fix `<address>` in the agent's `ossec.conf`, restart the agent.
3. **Stale or lost key:** remove the old registration on the manager (`sudo /var/ossec/bin/manage_agents -r <ID>`), then request a new key from the agent (`sudo /var/ossec/bin/agent-auth -m siem.lab.example`) and restart it. The agent comes back with a new ID; update anything that referenced the old one.

## If it breaks

| What you see | What it means | What to do |
|---|---|---|
| 1514/1515 unreachable | Network or firewall in the way | Fix the path before installing |
| `Never connected` | Wrong manager address or blocked port | Check `ossec.conf`, then the ports |
| `Duplicate agent name` | The old registration is still on the manager | Re-enroll step 3 |
| `Duplicate agent name` right after a container rebuild | `client.keys` wasn't persisted on the host | Mount it from the host (2c) |
| PID file errors in a container | Root-owned files | `chown -R wazuh:wazuh /var/ossec` |
| Agent newer than manager | Version drift; the manager may refuse it | Reinstall at the manager's version and hold it |

## How to undo it

Linux: `apt-mark unhold wazuh-agent && apt-get purge -y wazuh-agent`. Windows: uninstall "Wazuh Agent" from Apps. Then remove the registration on the manager with `manage_agents -r <ID>`.
