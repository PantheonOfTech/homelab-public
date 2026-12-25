# Changelog
Sanitized mirror of the private engineering log. Newest first. Addressing uses RFC5737 doc ranges; hosts are role placeholders.

## 2026-12-24
- README refreshed: current topology (OpenWrt VM as the edge, rebuilt NAS, automation node), SIEM coverage stated as it actually is, and new problems-worked-through rows.
- Docs published (`docs/`): five SOPs written fresh for publishing (change control, Wazuh agent enrollment, Wazuh rule tuning, suspected-compromise first response, WAN outage triage) and two blameless postmortems (2026-11-30 WAN outage, 2026-12-24 SSH key rotation).
- Uraich published: one command patches the workstation (winget + Windows Update, drivers excluded, no auto-reboot), then runs a non-interactive apt/dnf update on every Linux host over SSH in parallel with a per-host log and a summary table. Wazuh packages held so agents never outrun the manager; reboots reported, never performed. `-Deploy` installs a sudoers rule scoped to the one script, checked with `visudo -c` first. Roster parser covered by Pester.
- Profile v7: `fieldip` / `dhcpip` / `homeip` / `ipgui` for switching the wired adapter between site networks, DHCP and a host-guarded home static; `profdir`; `home`; `editprofile` falls back to the ISE when VS Code isn't installed.
- CI: ShellCheck job (release binary pinned by version and SHA-256) over the shell scripts and git hooks; `.gitattributes` keeps shell scripts and hooks LF on Windows checkouts.
- Workstation GitHub SSH key rotated after a credential exposure in principle (passphrase hint, key file never left the machine): new ed25519 key held in the Windows OpenSSH agent, passphrase in the password manager, old key revoked on GitHub and deleted. Git routed through Windows OpenSSH (`core.sshCommand`).
- Account key scope reduced: two other account-wide SSH keys (SOC node, never used; field laptop) removed, leaving one workstation key as the only account key. SOC node moves to per-repo deploy keys; field laptop gets its own repo with a read-only deploy key.
- Loose credential files on the workstation (key exports and a config backup) moved into a BitLocker XTS-AES-256 virtual disk that stays unmounted when not in use; offline backups round-trip hash-verified before the originals were deleted.
- Access review of the old credential folder from Windows logs (session source, logon events, recent items, PowerShell transcripts): all activity traced to the owner.
- Lesson logged: the rotation was planned on 10-30 but sat undone for six weeks because it never went on the task tracker.

## 2026-12-14
- Private repo: SOP library (32 SOPs + template), lab update script and a WAN outage incident write-up committed; gitleaks run on the new commits before push (clean).

## 2026-11-22
- CI: `actions/setup-python` bumped to 7.1.0 via Dependabot (weekly SHA-pin updates).

## 2026-10-12
- CI added (`.github/workflows/ci.yml`): leak guard over every tracked file, gitleaks over full history on push, ruff + pytest, PSScriptAnalyzer + Pester on a Windows runner. Actions SHA-pinned, read-only token, no persisted checkout credentials, Dependabot for pin updates.
- Leak guard moved into the repo (`.githooks/`) so it is versioned and reviewable; real host names moved to an untracked local deny list. CGNAT (Tailscale) range and private key blocks added.
- Tests added: 17 pytest cases (cuairt inventory validation and exit codes, seala stamping, rollover and dry run), 7 Pester cases (Glas round trip, wrong password and tamper rejection, header, exports).
- cuairt 1.0.2 / seala 1.1.1: lint fixes for current ruff defaults; no behaviour change.
- README: AI use section added (Claude as engineering assistant, Co-Authored-By trailers); local-first wording narrowed to the lab itself.
- Seala 1.2.1: private Build-Header renamed Format-SealaHeader (PSScriptAnalyzer approved verbs); no behaviour change.
- Wording tightened on three older entries for the public mirror.
- Code/ published: shared PowerShell profile, Faire (scheduled watch scripts, alerts via Windows event log), Glas (AES-256/HMAC + DPAPI secrets), Seala (header stamper, PowerShell + Python), Cuairt (read-only lab sweep), ClearCache. Authored clean from the private repo; per-tool READMEs added.
- Seala 1.2.0 / seala.py 1.1: header owner from SEALA_OWNER, git user.name or login name instead of hard-coded.
- Glas secrets log and Faire backup defaults moved out of Documents (Controlled Folder Access blocks PowerShell writes there).
- Profile `pushscripts`: choose the target repo (menu, or `-Repo` with tab completion); public repos block staged `.nopush` files and need the repo name typed before committing.
- Faire config read once per run and cached; profile `reload` folded into Update-Profile; lint pass (PSScriptAnalyzer clean, ruff clean).
- Empty placeholder folders removed; README now lists only what is published; .gitignore extended for tool configs and secret material.
- README rebuilt around the lab: topology diagram, stack by layer, and problems worked through. 2026-05-25 entry corrected (802.1X turned out not to be required); original text kept struck through.

## 2026-07-04
- Session opened; standing conventions reaffirmed.

## 2026-07-03
- Public CHANGELOG sanitized mirror synced; private + public matched at full history.
- Changelog rebuilt as continuous log; full project history backfilled; append-only policy locked.

## 2026-06-28
- ITSM pivot: SaaS dev-instance path dead (capacity), two commercial platforms rejected → self-hosted GLPI on the ITSM VM; planned second ITSM VM dropped.
- ITSM VM RAM doubled; Docker Compose stack: MariaDB 11.4 + GLPI 11.0.8 + Caddy reverse proxy; TLS SNI issue fixed via explicit SAN + default_sni.
- GLPI configured entirely via SQL/CLI: entity + location trees, native inventory enabled; inventory agents deployed to ITSM VM, hypervisor, workstation (MSI property injection failed silently — manual config workaround).
- SIEM agent enrolled for ITSM VM; linux-servers agent group created + assigned. Fleet verified: 7 agents, 2 disconnected flagged for follow-up.
- Domain controller patched (June 2026 CU, .NET sec, Defender defs); pre-patch snapshot taken, clean baseline preserved.
- Post-patch ~2600 SIEM alerts from update staging paths — false positives; telemetry pipeline validated, tuning deferred to baseline.
- Transient AD SRV-record DNS failure fixed (re-register + Netlogon restart); dcdiag clean.
- RSAT on workstation — remote AD/GPO/DNS management; direct DC GUI deprecated.

## 2026-06-27
- ITSM VM built on hypervisor: OVMF/q35, Ubuntu 24.04.4; hardened (full-upgrade, LAN-only firewall, key-only SSH); SIEM agent enrolled.
- Windows Server 2025 domain controller promoted + configured (AD DS + DNS, lab domain).

## 2026-06-25
- Node/VM/network docs committed as configs-as-code (7 nodes, 2 VMs, network gear); doc format standardized.
- Top-level READMEs both repos; public brand + links added.
- Mobile endpoint backup complete (checksummed tarballs, verified); OS rebuild locked: Fedora 44, Btrfs+LUKS, surface kernel, containerized Kali, SIEM agent. 12-phase runbook in progress.

## 2026-06-24
- Public repo created (MIT); automated leak-guard pre-commit hook (blocks private addressing, MACs, key fingerprints, secret file types).
- Remote-auth key rotated + re-enrolled.
- Encrypted legacy drive recovery workflow staged: read-only recon (health, encryption fingerprinting, header inspection), noexec mount + AV scan before any exfil. Paused pending cable.

## 2026-06-21
- Private repo created; GPG-backed transparent secret encryption (git-crypt) initialized + verified pre-push; key-based remote auth established.

## 2026-06-17
- M6 cage nuts locked as unified fastener standard across all 3 racks (19" 6U + two printed 10" racks); hardware kit sourced ×2.
- Rack depth ground-truthed; 4U full-ATX chassis selected for hypervisor's next home; current SFF box to be repurposed as router/backup-DNS node.
- Physical topology confirmed: edge router → edge switch (storage/SOC/services nodes + printers) + core switch (hypervisor/workstations).

## 2026-06-16
- Obsidian knowledge base locked: 4 pillars + capture inbox, controlled tag vocabulary, full template set. Split: Obsidian owns knowledge, git owns configs-as-code.

## 2026-06-14
- Meshtastic selected over MeshCore for SOC-logged home mesh (MQTT maturity). Portable LoRa terminal locked: nRF52840 platform, I2C keyboard, e-ink, LiFePO4, RF-switched antennas (no hot-switching).
- CAD: NURBS modeler trial started; Fusion 360 deferred to CNC CAM (license terms).

## 2026-06-13
- Desktop CNC purchase gate set (spindle RPM + work area verification required); toolchain KiCad → FlatCAM → Gcode.

## 2026-06-12
- STL library catalogued; compatibility flags raised (wrong switch-model mount, missing AP mount, uncommitted rack-frame standard).
- First from-scratch printable part generated programmatically (watertight cradle tray for edge switch); 1U winged version gated on caliper measurements.

## 2026-06-11
- FDM printer commissioning P0–P2: serial recon + full EEPROM dump (modified Marlin, ABL present but disabled, leadscrew swap identified from steps/mm, extruder calibrated); mechanical pass; ABL re-enabled, Z-offset calibrated + saved. First-print failure root-caused (Z height + bed contamination) and corrected.
- NAS physically relocated — drive seating verification flagged for next power-up.

## 2026-06-10
- Used FDM printer acquired (CoreXY, ABL); premium printer deferred.

## 2026-06-09
- Structured network audit opened: inventory recon, per-host health, posture (service scans, SIEM compliance API, agent connectivity, DNS path). SIEM VM blockers documented.
- Ticketing evaluation started; heavier stacks RAM-blocked.

## 2026-05-28
- Post-migration SIEM agent recovery: 3 agents repointed to new manager address (per-platform methods incl. container dual-fix); 2 fresh enrolls (hypervisor + one more endpoint).

## 2026-05-27
- Subnet migration completed; ISP mesh gateway removed, temp edge router in place.

## 2026-05-25
- SIEM manager deployed manager-only (indexer/dashboard deferred pending RAM); API credentials rotated safely; 3 agents enrolled; container agent ownership bug root-caused + fixed; clean-base snapshot.
- ~~ISP 802.1X EAP-TLS discovered on fiber gateway — direct replacement dead; IP-passthrough architecture adopted;~~ hypervisor port map locked.
  - Correction (2026-10-12): the gateway only appeared to require 802.1X. The ISP technician later confirmed it was not required, and the ISP gateway was replaced directly (see 2026-05-27).

## 2026-05-23
- Dual-NIC + storage expansion on hypervisor; edge router VM deployed. Bridge loop incident root-caused → loopback detection enabled on core switch. Netmask default lesson logged.

## Init — repo scaffolded, encrypted configs enabled
