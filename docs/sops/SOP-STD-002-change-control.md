# SOP-STD-002: Approvals and change control

| | |
|---|---|
| **Applies to** | Every host, every change, every tool and agent |
| **Status** | Active |

## TL;DR

Look first, change second. Anything that changes, deletes or sends something waits for a typed approval. Back up before, prove it worked after, write it down.

## Why this exists

Most outages are self-inflicted: the right command on the wrong machine, or a change nobody can undo. These rules keep every change small, approved, reversible and recorded.

## The rules

1. **Read-only first.** Status, list, show, `--dry-run`, `-WhatIf`, `nixos-rebuild dry-build`. Confirm the starting point is what you think it is.
2. **Approval for anything that changes, deletes or sends.** Installs, config edits, restarts, reboots, deletes, `git push`, sending a message. The approval is typed. Silence is not a yes.
3. **Voice is never an approval.** Anyone can say "yes" near a microphone.
4. **Every command says where it runs.** A **Run on** line above every block: host, shell. Running something on the wrong host is the most common way to break things.
5. **Undo plan before you start.** VM snapshot, config backup, repo pushed. If there's no way back, say so in bold before asking.
6. **One change at a time.** Change, check, then the next. When something breaks, you know which change did it.
7. **Prove it worked.** "The command finished" is not proof. The service is up, the page loads, the agent shows Active.
8. **Log it** with a real timestamp.
9. **Scripts and AI agents follow the same rules.** An agent never approves its own actions. A rule-based gate sits between any agent and the tools it can call; the model is not trusted to police itself.
10. **Check third-party tools before they run.** Look for hidden telemetry and hard-coded vendor hosts, pin versions, and try them on an isolated VM with no real credentials.

## What needs approval

| Needs approval | Doesn't |
|---|---|
| Install, remove or update software | Status checks, listing, reading logs |
| Edit a config file | Dry runs and previews |
| Restart a service, reboot a host | Read-only sweeps and scans of your own hosts |
| Firewall, DNS, DHCP, router changes | Reading files and docs |
| `git push`, publishing, sending messages | Drafting something that isn't sent |
| Deleting anything | Taking a snapshot |
| Changing passwords or keys | Writing to the changelog |

## Steps for any change

1. **Write the plan in one line:** what, which host, why, how to undo it.
2. **Run the read-only checks** and look at the output.
3. **Ask for approval,** naming the exact host and commands. For anything destructive, name the exact target (disk, file, VM ID).
4. **Back up or snapshot.**
5. **Make the change.**
6. **Check it worked.**
7. **Log it.**

If the plan changes halfway, show what changed ("step 4 replaced by ...") and get approval again. An approval covers the steps that were shown, not later additions.

## If it breaks

| What you see | What to do |
|---|---|
| The change didn't do what you expected | Stop. Don't stack a second change on top. Undo, then rethink |
| You ran it on the wrong host | Stop. Write down exactly what ran where. Undo on that host first |
| There's no undo and it's broken | Stop and write down the current state before touching anything else |
| A firewall, SSH or network change could lock you out | Arm an auto-revert timer before the change and cancel it only once access is confirmed |

## How to undo it

Every SOP has its own undo section. That's what rule 5 is for.
