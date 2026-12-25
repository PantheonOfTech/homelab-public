# Docs

How the lab is run, written for publishing. The private repo has the full set with real hosts and addresses; these are written from scratch for this repo, never copied and scrubbed. Host names are role names and addresses come from the RFC 5737 documentation ranges.

## SOPs

A Standard Operating Procedure is step-by-step directions for one job, written so it gets done the same way every time. Every SOP follows the same shape: TL;DR, why it exists, before you start, steps with a **Run on** line, how to check it worked, what to do if it breaks, and how to undo it.

| ID | Title | What it shows |
|----|-------|---------------|
| [SOP-STD-002](sops/SOP-STD-002-change-control.md) | Approvals and change control | The rules every change in the lab follows, including changes made by scripts and AI agents |
| [SOP-SEC-001](sops/SOP-SEC-001-wazuh-agent-enrollment.md) | Wazuh agent enrollment and re-enrollment | Linux, Windows and containerized agents; version pinning; the failure modes actually hit |
| [SOP-SEC-002](sops/SOP-SEC-002-wazuh-rule-tuning.md) | Wazuh rule tuning | Silencing a false positive without blinding the SIEM, tested with `wazuh-logtest` first |
| [SOP-INC-002](sops/SOP-INC-002-suspected-compromise.md) | Suspected compromise: the first 30 minutes | Preserve, isolate, capture, rotate, then fix |
| [SOP-INC-003](sops/SOP-INC-003-wan-outage-triage.md) | WAN outage triage | Working out from the client to the wall jack, one layer at a time |

## Postmortems

Blameless write-ups of things that went wrong: timeline, root cause, what changed.

| Date | Title |
|------|-------|
| 2026-11-30 | [WAN outage: ISP line dead at the wall jack](postmortems/2026-11-30-wan-outage.md) |
| 2026-12-24 | [SSH key passphrase-hint exposure and a rotation that waited six weeks](postmortems/2026-12-24-ssh-key-rotation.md) |
