# SOP-SEC-002: Wazuh rule tuning (silence a false positive safely)

| | |
|---|---|
| **Applies to** | SIEM manager |
| **Status** | Active |
| **Approval** | Yes for saving the rule and restarting the manager. Testing is read-only |

## TL;DR

Back up the rules file, write the narrowest possible child rule, prove it with `wazuh-logtest` against both the noisy line **and** a line that must still alert, then restart.

## Why this exists

Too many junk alerts hide the real ones. But a careless rule can silence a real attack, and a broken rules file stops the manager from starting at all. Test first, every time.

## Conventions

- Custom rule IDs live in **100000-120000**. Keep a register of used IDs in the repo so numbers never collide.
- Every tuning rule hangs off a specific parent with `<if_sid>`, and matches on a specific field. Never tune on a whole rule ID alone.
- Prefer **lowering a level or adding frequency/timeframe** over `level="0"` when the event still has some value.

## Steps

### 1. Back up the rules file

**Run on:** SIEM manager · bash

```bash
sudo cp -a /var/ossec/etc/rules/local_rules.xml /var/ossec/etc/rules/local_rules.xml.$(date +%Y%m%d-%H%M).bak
```

### 2. Get the facts from the alert

In the dashboard, open the noisy alert and copy `rule.id`, the exact field names involved, and the `full_log` text.

### 3. Write the child rule

**Run on:** SIEM manager · bash

```bash
sudo nano /var/ossec/etc/rules/local_rules.xml
```

Two shapes, simplified for publishing.

A PowerShell execution-policy self-test creates harmless temp files that a file-creation rule flags.

```xml
<group name="local,tuning,">
  <rule id="100200" level="0">
    <if_sid>PARENT_RULE_ID</if_sid>
    <field name="win.eventdata.targetFilename" type="pcre2">\\__PSScriptPolicyTest_[a-z0-9]+\.[a-z0-9]+\.ps1$</field>
    <description>Tuning: PowerShell execution-policy test file (harmless)</description>
  </rule>
</group>
```

A firewall-drop alert that fired on one-off internet scanners, retuned to need repeated hits from the same source (in the lab this cut a noisy alert from a fixed 5-in-5-minutes threshold to 10-in-10-minutes at a lower level).

```xml
<rule id="100603" level="7" frequency="10" timeframe="600" ignore="600">
  <if_matched_sid>100601</if_matched_sid>
  <same_srcip />
  <description>Firewall: repeated drops from one source (10 in 10 min)</description>
</rule>
```

**Why:** `if_sid` / `if_matched_sid` scope the rule to one parent. The field match narrows it to the exact harmless case. `frequency` + `timeframe` + `same_srcip` turn background noise into a signal about one persistent source; `ignore` stops it re-firing every second during a burst.

### 4. Test it (read-only)

**Run on:** SIEM manager · bash

```bash
sudo /var/ossec/bin/wazuh-logtest
```

Paste the noisy `full_log` line: phase 3 must show **your** rule. Then paste a line that **should** still alert: it must still hit the original rule. Ctrl+C to exit.

### 5. Restart the manager

**Run on:** SIEM manager · bash

```bash
sudo systemctl restart wazuh-manager && sudo systemctl status wazuh-manager --no-pager
```

`active (running)` is the pass. Anything else: go to "If it breaks."

### 6. Record it

Add the ID to the register, copy the rule into the repo, log it with a timestamp. Note the alert volume before and after.

## Check it worked

The false positive stops over the next hour, and other alerts from the same host keep arriving. For frequency rules, compare 24 hours of volume against the baseline you noted.

## If it breaks

| What you see | What it means | What to do |
|---|---|---|
| Manager won't start | Bad XML or a duplicate rule ID | Restore the backup, restart, fix and re-test |
| logtest doesn't show your rule | Wrong parent ID, or the field name or pattern doesn't match | Re-check the exact field names in the alert |
| Real alerts stopped too | The match is too wide | Roll back now, then narrow it |

## How to undo it

**Run on:** SIEM manager · bash

```bash
sudo cp -a /var/ossec/etc/rules/local_rules.xml.YYYYMMDD-HHMM.bak /var/ossec/etc/rules/local_rules.xml
sudo systemctl restart wazuh-manager
```
