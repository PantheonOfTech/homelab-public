# SOP-INC-003: WAN outage triage

| | |
|---|---|
| **Applies to** | Internet down for the house and lab |
| **Status** | Active (written from the 2026-11-30 outage, see the [postmortem](../postmortems/2026-11-30-wan-outage.md)) |
| **Approval** | Read-only checks need none. Reboots and config changes do |

## TL;DR

Work outward one layer at a time: client, LAN, router, WAN port, wall jack, ISP. Prove each layer before blaming the next. **If lab work happened recently, it is still not automatically the cause.** Don't roll anything back until a layer actually points at it.

## Why this exists

An outage right after an evening of config work looks like a config problem. In the outage this SOP came from, the cause was a dead line at the wall jack, and the only thing triage changed was rebooting the hypervisor, which knocked two VMs offline because they weren't set to start at boot.

## Layout this assumes

```
ISP ONT / wall jack -> hypervisor NIC port 2 (WAN bridge) -> OpenWrt router VM -> hypervisor NIC port 1 (LAN bridge) -> switches -> everything else
```

The router being a VM means a hypervisor reboot takes the internet down with it. Treat a hypervisor reboot as a change, not a troubleshooting step.

## Steps

### 1. Is it everyone, or one machine?

Phone on Wi-Fi, a second wired machine. If only one machine is affected, this is the wrong SOP.

### 2. LAN layer (read-only)

**Run on:** any wired workstation · PowerShell

```powershell
Test-Connection 192.0.2.1 -Count 2      # router LAN
Test-Connection 192.0.2.9 -Count 2      # DNS node
Test-Connection 1.1.1.1 -Count 2        # internet by IP
Resolve-DnsName example.com             # DNS
```

LAN answers but 1.1.1.1 doesn't: the problem is at the router or beyond. 1.1.1.1 answers but names don't resolve: it's DNS, not the WAN.

### 3. Router layer (read-only)

**Run on:** router VM · ash

```sh
ifstatus wan | grep -E '"up"|address|nexthop'
ip neigh show dev "$(ifstatus wan | jsonfilter -e '@.l3_device')"
logread | tail -n 50
```

A WAN that's "up" with an address, but a gateway stuck at `INCOMPLETE` in the neighbor table, means nothing is answering on the wire. Look further out.

### 4. Physical WAN port (read-only)

**Run on:** hypervisor · bash

```bash
ip -br link
```

The WAN NIC port showing `NO-CARRIER` means no electrical link. Check the lights on the port and the ONT.

### 5. Prove the line itself

Take a known-good cable from the **wall jack** straight into a laptop. No link light and "media disconnected" on the laptop means the line is dead upstream of the house wiring. That's the ISP's problem: call them, and stop changing things in the lab.

### 6. When it comes back

**Run on:** any wired workstation · PowerShell

```powershell
Test-Connection 1.1.1.1 -Count 2; Resolve-DnsName example.com
```

Then confirm every VM is running, not just the router. A WAN change can come back with a **new public IP**; update anything that allowlists it.

## Check it worked

Internet and DNS from a wired and a wireless client, router WAN up with a reachable gateway, every VM running, SIEM agents reconnected.

## If it breaks

| What you see | What it means | What to do |
|---|---|---|
| VMs stopped after a hypervisor reboot | Start-at-boot not set | `qm set <VMID> --onboot 1 --startup order=N`, then start them |
| Router gets a lease but no traffic | Upstream gateway not answering | Step 4 and 5, then the ISP |
| Internet by IP works, names don't | DNS node or forwarders | Check the DNS node, not the WAN |

## How to undo it

Triage is read-only until step 5. If a reboot or change was made along the way, record it in the timeline so it can be reviewed afterwards.
