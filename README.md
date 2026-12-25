# homelab-public

[![CI](https://github.com/PantheonOfTech/homelab-public/actions/workflows/ci.yml/badge.svg)](https://github.com/PantheonOfTech/homelab-public/actions/workflows/ci.yml)

> Part of **TechPanthéon**: purple-team homelab, detection engineering, and 3D-printed hardware.

I run a self-hosted lab at home that I treat like a small production environment. It has a Proxmox VE hypervisor carrying the edge router, SIEM, domain controller and ticketing system, a managed switched network, a NAS, and a handful of NixOS and Linux nodes. I use it to practice SOC work, detection engineering and infrastructure automation on real systems instead of tutorials, and I write down what breaks.

This repo is the public side of that lab. The real configs, addressing and secrets live in a private repo (git-crypt encrypted) and never come here. What is here is written clean for publishing.

## Links
- **Website:** https://www.pantheonoftech.com
- **Linktree:** https://linktr.ee/pantheonoftech

## The lab

```mermaid
flowchart TB
    isp["ISP fiber ONT"] --> wan["Hypervisor NIC port 2<br/>(WAN bridge)"]
    subgraph hv["Proxmox VE hypervisor (dual-port NIC)"]
        wan --> rtr["OpenWrt router VM<br/>edge firewall, DHCP, SQM"]
        rtr --> lan["NIC port 1 (LAN bridge)"]
        siem["SIEM manager VM<br/>Wazuh + host firewall"]
        dc["Domain controller VM<br/>Windows Server 2025"]
        itsm["ITSM VM<br/>GLPI on Docker Compose"]
    end
    lan --> sw["Switches<br/>24-port managed core + second switch"]
    sw --> aps["Two Wi-Fi access points"]
    sw --> nas["NAS<br/>TrueNAS"]
    sw --> dnsmon["DNS + monitoring node<br/>NixOS: Pi-hole, Netdata, Uptime Kuma"]
    sw --> auto["Automation node<br/>NixOS: n8n"]
    sw --> soc["SOC node<br/>Kali"]
    sw --> ws["Workstations and laptops"]
    siem -. agents .-> ws
    siem -. agents .-> soc
    siem -. agents .-> dnsmon
    siem -. agents .-> auto
    siem -. agents .-> dc
    rtr -. firewall logs .-> siem
    ts(("Tailscale overlay")) -. remote access .- dnsmon
```

Host names and addresses are left out on purpose. In the private repo every node has its own doc, and configs are tracked as code.

| Layer | What runs there |
|-------|-----------------|
| Network | OpenWrt router VM as the edge (cut over from a consumer router in Nov 2026) with SQM for bufferbloat, a 24-port managed core switch plus a second switch, two Wi-Fi access points, Tailscale overlay for remote access |
| Compute | Proxmox VE with a dual-port Intel NIC (WAN and LAN bridges), running the router, SIEM, directory and ITSM VMs. Snapshots before changes; critical VMs start at boot in a set order |
| Security monitoring | Wazuh manager with eight agents across Linux servers, Windows endpoints, the hypervisor and the domain controller, grouped by role. Custom rules include firewall-drop alerting from the router, tuned for repeat sources. Host firewall on the manager |
| Identity | Windows Server 2025 domain controller with AD DS and DNS, managed remotely with RSAT. Tiered admin accounts (domain, server, workstation) |
| DNS and uptime | NixOS node running Pi-hole with internal names, Netdata and Uptime Kuma |
| IT service management | GLPI 11 on MariaDB 11.4 behind a Caddy reverse proxy (Docker Compose), with inventory agents reporting in |
| Automation | n8n on a NixOS node; [uraich](Code/PowerShell/Uraich/README.md) patches every Linux host and the workstation from one command |
| Storage | TrueNAS: mirrored boot devices and a mirrored archive pool, rebuilt in Dec 2026 |
| Local AI | Local models run on the workstation (llama.cpp, Ollama), with an offline model archive |
| Knowledge and config | Obsidian for notes, git for configs and SOPs, private repo encrypted with git-crypt, credentials in a password manager and an encrypted vault |
| Fabrication | FDM printer commissioned from a full EEPROM dump, printed 10" racks, parts generated in code |

## Problems I have worked through

These come from the [changelog](CHANGELOG.md) and the [postmortems](docs/README.md#postmortems), which have the full story.

| Problem | What I did |
|---------|-----------|
| Whole-house internet outage right after an evening of lab changes | Worked outward layer by layer instead of rolling anything back; a cable from the wall jack into a laptop proved the ISP line was dead. Found two critical VMs didn't start after the hypervisor reboot and fixed their boot order. [Postmortem](docs/postmortems/2026-11-30-wan-outage.md) |
| An SSH key's passphrase hint ended up in a photo, and the planned rotation stalled for six weeks | Rotated and revoked the key, cut the account down to one SSH key, moved loose credential files into an encrypted vault with verified backups, and traced every access from Windows logs. [Postmortem](docs/postmortems/2026-12-24-ssh-key-rotation.md) |
| Replacing the consumer edge router without a long outage | Staged an OpenWrt VM on the hypervisor and cut over with a runbook and rollback; the baseline bufferbloat test graded A at about 900 Mbps each way |
| Firewall-drop alerts fired on every one-off internet scanner | Measured a baseline first, then retuned the rule to need repeated drops from one source within a window ([SOP-SEC-002](docs/sops/SOP-SEC-002-wazuh-rule-tuning.md)) |
| The NAS stopped booting and its archive pool came back degraded | Fixed the power supply, reinstalled onto a mirrored pair of boot devices, restored the saved config, and scrubbed the archive clean twice |
| Bridge loop after adding a dual-port NIC to the hypervisor: both ports ended up on the same switch while the router VM was bridging them | Found the cause, fixed the cabling and turned on loopback detection on the core switch |
| A subnet migration left every SIEM agent pointed at the old manager address | Repointed each one with the method its platform needed, and started moving agents to a DNS name so the next re-address doesn't strand them |
| A containerized SIEM agent lost its identity on every rebuild | Persisted its key file on the host and mounted it in ([SOP-SEC-001](docs/sops/SOP-SEC-001-wazuh-agent-enrollment.md)) |
| SIEM flagged 1 critical and 22 high findings on the hypervisor | Checked them against Debian's security tracker with debsecan, showed the critical was a false positive caused by backport version numbering, and sorted the rest into fixed, no-fix-yet and accept-the-risk |
| GLPI behind Caddy failed TLS on SNI | Added an explicit SAN and set a default SNI |
| About 2,600 SIEM alerts right after patching the domain controller | Confirmed they came from update staging paths, treated them as false positives and moved tuning into the baseline work |
| Active Directory SRV records stopped resolving | Re-registered them, restarted Netlogon, confirmed a clean dcdiag |

## What's in this repo

| Path | Contents |
|------|----------|
| [`Code/`](Code/README.md) | PowerShell, Python and shell tooling: a shared profile with SOC triage and field-network helpers, **Faire** (scheduled watch scripts that alert through the Windows event log), **Glas** (AES-256/HMAC and DPAPI secrets), **Seala** (script header stamper), **Cuairt** (read-only lab sweep with Wazuh agent state), **Uraich** (lab patching over SSH) |
| [`docs/`](docs/README.md) | Public SOPs (change control, Wazuh enrollment and tuning, incident first response, WAN triage) and blameless postmortems |
| [`tests/`](tests) | pytest for cuairt and seala, Pester for Glas and the uraich roster parser |
| [`.githooks/`](.githooks/leak-guard.sh) | The leak guard, versioned with the repo so it can be reviewed |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | CI that runs on every push |
| [`CHANGELOG.md`](CHANGELOG.md) | Sanitized mirror of the private engineering log |

Each tool folder has its own README with install, usage and security notes.

Some tools stay private for now. **Tasgaidh** (Gaelic: store, treasury) keeps an offline archive of local AI models catalogued and verified.

## Checks

Every push runs [CI](.github/workflows/ci.yml): the leak guard over every tracked file, gitleaks over the full history, ruff and pytest for the Python tools, PSScriptAnalyzer and Pester on a Windows runner for the PowerShell, and ShellCheck for the shell scripts and git hooks. Actions are pinned to commit SHAs, tool versions are pinned (ShellCheck by version and SHA-256), the workflow token is read-only, and Dependabot proposes the pin updates.

## How I run it

The lab itself is self-hosted and local first, with no telemetry. Git owns configuration and Obsidian owns knowledge. Every change follows the same [change-control SOP](docs/sops/SOP-STD-002-change-control.md): a read-only pass first, a typed approval for anything that changes, deletes or sends, a backup before and a check after, and a timestamped log entry. If something can be automated, I automate it.

## AI use

I use Claude, Anthropic's AI assistant, as an engineering partner on this repo. It reviews the code, drafts changes like the leak guard, tests, CI workflow and documentation, and I decide what goes in. I read every change and run it on my own machine before pushing, lint and tests have to pass locally and in CI, and nothing destructive runs without my explicit confirmation. From October 2026 on, commits Claude helped write carry a `Co-Authored-By: Claude` trailer, so the history shows which ones they are. I'm accountable for everything here and can walk through any of it.

## Sanitization
Internal addressing is swapped for RFC 5737 documentation ranges (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), example domains use the reserved `.example` TLD, and host names are replaced with role names. User paths, real inventories and anything tied to an employer or client stay in the private repo. The [leak guard](.githooks/leak-guard.sh) blocks private and CGNAT addressing, MACs, key fingerprints, private key blocks and secret file types. It runs as the pre-commit hook (`git config core.hooksPath .githooks`) and again in CI. Real host names go in an untracked local deny list, so the list itself never gets published.

## License
MIT, see [LICENSE](LICENSE).

## Changelog
See [CHANGELOG.md](CHANGELOG.md).
