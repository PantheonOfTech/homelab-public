# Uraich

Patches the whole lab from one Windows workstation. *Uraich* is Gaelic for refresh or renew.

`uraich` does two things, in this order:

1. **Local pass.** `winget upgrade --all`, then Windows Update through PSWindowsUpdate with drivers excluded and no automatic reboot.
2. **Linux fan-out.** Runs [`uraich.sh`](../../Bash/uraich.sh) on every host in the roster over SSH, all at once as background jobs, and writes one log per host. At the end you get a table: host, OK / FAIL / UNREACHABLE, whether a reboot is needed, minutes taken, log path.

The run never prompts. SSH uses `BatchMode=yes`, so a host that wants a password or presents a new host key fails fast instead of hanging the whole run.

## What uraich.sh does on each host

- **apt hosts** (Debian, Ubuntu, Kali, Proxmox): `update`, `full-upgrade`, `autoremove --purge`, all non-interactive. Local config files are kept on upgrade (`--force-confold`), and it waits up to five minutes for the dpkg lock instead of failing.
- **dnf hosts** (Fedora): `dnf -y upgrade --refresh`.
- **Wazuh packages are held** (`apt-mark hold`) wherever they're installed. An agent must never be newer than its manager, and the manager stack gets upgraded deliberately, in order, by hand.
- **Reboots are reported, never performed.** If `/var/run/reboot-required` exists it prints `REBOOT-REQUIRED`, which shows up in the summary table.

## Setup

1. Copy `uraich.hosts.example.csv` to `uraich.hosts.csv` (gitignored) and fill in your hosts:

   | Column | Meaning |
   |--------|---------|
   | `Name` | Label used in logs and with `-Only` |
   | `Ip` | Address or DNS name |
   | `User` | SSH login. `root` runs uraich directly; anyone else goes through `sudo -n` |
   | `Nix` | `1` for NixOS hosts, where uraich comes from the system profile instead of `/usr/local/sbin` |
   | `Skip` | Any text here lists the host with that reason and never touches it (routers, the SIEM manager, Windows servers) |

2. Make sure your SSH key is trusted on each host.
3. Deploy once per host. This copies the script to `/usr/local/sbin/uraich` (root:root, 0755) and, for non-root logins, adds a sudoers rule that allows **only that file, with no arguments**. The rule is checked with `visudo -c` before it goes live, because a broken sudoers file can lock you out of sudo.

   ```powershell
   . .\Update-Lab.ps1
   uraich -Deploy -WhatIf     # see which hosts it would touch
   uraich -Deploy             # interactive: asks for each host's sudo password once
   ```

   NixOS hosts are skipped by `-Deploy`. Install uraich from the host's own configuration instead.

## Usage

```powershell
uraich                   # local pass, then every non-skipped host
uraich -Only hv01,dns01  # just these hosts (no local pass)
uraich -SkipLocal        # Linux hosts only
uraich -WhatIf           # list what would run, change nothing
```

Run it from an elevated shell if you want the Windows Update step; otherwise winget still runs and Windows Update is marked `WU-SKIPPED`. Logs go to `~\Logs\uraich\<yyyy-MM-dd_HHmm>\`.

## Security notes

- The sudoers rule is the narrowest that works: one user, one absolute path, no arguments, `NOPASSWD` only for that path. The script itself is root-owned and not writable by the login user, so the rule can't be turned into a general root shell by editing the file.
- `StrictHostKeyChecking=accept-new` trusts a host key the first time and refuses a changed one afterwards. Clear the old entry from `known_hosts` on purpose when a host is rebuilt.
- Use a passphrase-protected key held in an agent, so the run never needs the passphrase typed.

## Tests

`tests/Uraich.Tests.ps1` covers the roster parser (`Get-UraichTarget`): filtering, root vs sudo commands, the NixOS path, skip reasons and a missing roster. `uraich.sh` is checked with ShellCheck in CI.

## Next

An Ansible port of the Linux side is planned; this version is the baseline it has to match.
