# Postmortem: WAN outage, 2026-11-30 (ISP line dead at the wall jack)

| | |
|---|---|
| **Severity** | SEV-2: whole house and lab offline, no data lost |
| **Duration** | About 1 h 45 min of internet loss (~01:00 to ~02:45 CST); two VMs down a further hour |
| **Root cause** | ISP line had no link at the wall jack. Nothing in the lab caused it |
| **Format** | Blameless |

## Summary

The internet dropped for the whole house shortly after a long evening of lab changes, so it looked like a config problem. It wasn't. A known-good cable from the wall jack straight into a laptop showed no link at all, which put the fault upstream of the house. The line came back on its own about an hour and three quarters later, with a new public IP.

The one self-inflicted part: the hypervisor was rebooted during triage, and the SIEM manager and domain controller VMs didn't come back because they weren't set to start at boot.

## Impact

| What | Down for | Notes |
|---|---|---|
| Internet, whole house | ~1 h 45 min | Wired and both Wi-Fi access points |
| SIEM manager VM | ~1 h | Didn't auto-start after the hypervisor reboot |
| Domain controller VM | ~1 h | Same |
| Everything else on the hypervisor | ~2 min | The reboot |

LAN, internal DNS and the router stayed up throughout. No data was lost.

## What had changed beforehand (not the cause)

Earlier that evening: a SIEM alert rule was retuned, a host firewall was enabled on the SIEM manager, and prep work for a network change (snapshots, config backups, internal DNS records, SIEM agents moved to a DNS name). None of it touched the WAN path. That had to be proven, not assumed.

## Timeline (CST)

| Time | Event |
|---|---|
| Before 01:00 | ISP DHCP moved the router's WAN to a different address and gateway |
| ~01:00 | Last inbound traffic logged on the router. Internet scanners hit every few seconds, so this is effectively when traffic stopped |
| 01:04 | From a workstation: router and DNS node answer, `1.1.1.1` doesn't |
| 01:22 | Router: WAN logically up with an address, gateway stuck at `INCOMPLETE` in the neighbor table |
| 01:34 | Router: `ifup wan` gets no new lease, `Network unreachable` |
| 01:52 | Hypervisor: the WAN NIC port shows `NO-CARRIER` and no link lights. First real clue: no physical link |
| ~01:56 | Hypervisor rebooted. Still no link afterwards |
| 02:06-02:14 | Laptop on a phone hotspot. Known-good cable from the wall jack into the laptop: media disconnected, no lights. **Line confirmed dead upstream of the house** |
| ~02:45 | Line came back on the ISP side; router got a new lease by itself |
| 02:49 | Health check: internet and DNS fine, WAN up. **SIEM manager and DC VMs stopped** |
| 02:53 | Both set to start at boot with a defined order, and started |
| 02:54 | SIEM services, host firewall and agent connections confirmed; DC reachable |

## Root cause

The ISP's line lost link at the wall jack. Nothing on the lab side caused or could fix it.

## Contributing factors

- **Router as a VM.** A hypervisor reboot is also a router reboot and a SIEM reboot. Rebooting it during triage turned a WAN outage into a partial lab outage.
- **No start-at-boot on two critical VMs.** Nobody noticed until a reboot happened.
- **Recency bias.** A lot of change earlier that evening made it tempting to start rolling things back. Working outward layer by layer prevented that.

## What went well

- Triage stayed read-only until the physical layer pointed outside the house.
- No config was rolled back, so nothing good got undone in a panic.
- A phone hotspot kept the investigation going with the main line dead.

## What changed

| Change | Why |
|---|---|
| SIEM manager and DC set to start at boot, with an explicit order | So a hypervisor reboot brings back the security and identity stack by itself |
| [SOP-INC-003 WAN outage triage](../sops/SOP-INC-003-wan-outage-triage.md) written | Layer-by-layer order, with the wall-jack test as the decider |
| Hypervisor reboot treated as a change, not a troubleshooting step | Because the router lives on it |
| Note to check public-IP allowlists after an ISP outage | The line came back with a new address |
