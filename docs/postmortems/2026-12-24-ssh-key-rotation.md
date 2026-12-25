# Postmortem: SSH key passphrase-hint exposure, and a rotation that waited six weeks

| | |
|---|---|
| **Severity** | SEV-3: credential exposed in principle, no sign of misuse |
| **Window** | 2026-10-30 (exposure) to 2026-12-24 (old key revoked) |
| **Root cause** | A passphrase hint written on paper; the planned fix was never put on the task tracker |
| **Format** | Blameless |

## Summary

On 2026-10-30, the passphrase hint for the workstation's GitHub SSH key showed up in the background of a photo shared in a private conversation. The photo was deleted the same day and a full rotation plan was written, but the rotation never happened.

During a routine repo review on 2026-12-14, a passphrase prompt named the old key. Its file date confirmed it predated the exposure: the exposed key was still the account's login key, six weeks later.

On 2026-12-24 the key was rotated and revoked, the account's SSH keys were cut down to one, and the loose credential files sitting next to it were moved into an encrypted container.

## Impact

| What | Exposure |
|---|---|
| GitHub account SSH key | Passphrase hint exposed. The private key file itself never left the workstation |
| Account-wide access | Read and write to every repo, through the old key and two other account keys |
| A folder of loose credential files on the workstation | Encrypted with Windows EFS and readable only by the owner's account, but readable by any process running as that user |

No misuse was found in what was checked: the account's key list, each key's last-used date, and Windows logs on the workstation.

## Timeline

| When | Event |
|---|---|
| 2026-10-30 | Hint exposed in a photo; photo deleted; eight-phase rotation plan written. **Not executed, not tracked** |
| 2026-12-14 | Repo review: the push prompt named the old key; its creation date predates the exposure. Rotation put on the task tracker as top priority |
| 2026-12-14 | Rotation paused to review a folder of loose credential files next to the SSH keys. Confirmed EFS AES-256 with an owner-only ACL. No password manager available to hold new secrets |
| 2026-12-24 | Access review of that folder from Windows logs: every touch traced to the owner at the console. No remote session |
| 2026-12-24 | Backups of the repo encryption key and the EFS certificate saved to a password manager, each **round-trip verified** by hash before anything was deleted |
| 2026-12-24 | Credential files moved into a BitLocker XTS-AES-256 virtual disk (passphrase and recovery key in the password manager), hashes matched, originals deleted, lock and unlock tested |
| 2026-12-24 | New ed25519 key generated and loaded into the Windows OpenSSH agent; passphrase in the password manager. Git pointed at Windows OpenSSH |
| 2026-12-24 | First registration on GitHub didn't take (`Permission denied (publickey)`). Fingerprints compared against GitHub's public key list showed it was missing; re-added as an authentication key; `ssh -T` and `git ls-remote` pass |
| 2026-12-24 | Old key revoked on GitHub (confirmed gone from the public key list) and deleted locally |
| 2026-12-24 | The other two account keys reviewed: one for the SOC node, never used in two months; one for the field laptop, in use. Both deleted |

## Root cause

1. **A passphrase hint on paper.** That's how it ended up in a photo.
2. **The fix lived in a chat, not on the tracker.** A plan that isn't tracked doesn't resurface. It took an unrelated review to find it six weeks later.
3. **No password manager.** The self-hosted one had been repurposed, so there was nowhere safe to put a new passphrase or the backups. That was a quiet blocker on doing the rotation at all.

## Contributing factors

- **Account-wide keys on machines that didn't need them.** The SOC node's key had never been used; the field laptop's key could push to every repo, including the private one.
- **Loose credential files kept "temporarily" next to the SSH keys** for months.

## What went well

- The inventory before the rotation was read-only and found the real scope: GitHub only, no lab hosts trusted the old key.
- Nothing was revoked until the replacement was proven to work.
- Every backup was round-trip tested before any original was deleted.
- The first failed GitHub registration was diagnosed from fingerprints in a couple of commands, not guessed at.

## What changed

| Change | Why |
|---|---|
| One account-wide SSH key, on the main workstation only | Smallest blast radius for a lost or stolen machine |
| SOC node: per-repo deploy keys only | It never needed account-wide access |
| Field laptop: no account-wide key | A machine that travels shouldn't be able to push to everything |
| Passphrases live in the password manager, never on paper | Root cause 1 |
| Rotations and other planned security fixes go on the tracker the day they're planned | Root cause 2 |
| Loose credential files live in an encrypted container that stays unmounted | Closes the "any process running as the user" gap |
