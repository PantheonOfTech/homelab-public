#!/bin/sh
# =====================================================================
# uraich - non-interactive package update for the lab's Linux hosts
# (Gaelic "uraich": refresh, renew)
#
# Installed to : /usr/local/sbin/uraich   (root:root 0755)
# Runs as      : root, or `sudo -n /usr/local/sbin/uraich` through a
#                NOPASSWD sudoers rule scoped to this file only, no args
# Called by    : Update-Lab / `uraich` (Code/PowerShell/Uraich)
# Line endings : LF only (.gitattributes enforces it)
#
# Author       : Daniel J. Benoit (github.com/PantheonOfTech)
# License      : MIT - see LICENSE in the repo root
# Changelog
#   v1.0.0  apt (Debian/Ubuntu/Kali/Proxmox) + dnf (Fedora). Wazuh
#           packages held so agents never outrun the manager. A needed
#           reboot is reported, never performed.
# =====================================================================
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "uraich: must run as root" >&2
  exit 2
fi

# shellcheck source=/dev/null
. /etc/os-release
echo "== uraich on $(cat /proc/sys/kernel/hostname) (${PRETTY_NAME:-unknown}) $(date '+%F %T %Z')"

# apt-get with no prompts: wait up to 5 min for the dpkg lock, keep local
# config files on upgrade (confold), take the package default when unsure.
apt_q() {
  apt-get -q -y \
    -o DPkg::Lock::Timeout=300 \
    -o Dpkg::Options::=--force-confdef \
    -o Dpkg::Options::=--force-confold \
    "$@"
}

if command -v apt-get >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l

  # Wazuh: an agent must never be newer than its manager, and the manager
  # stack is upgraded deliberately, in order, by hand. Hold whatever is installed.
  for p in wazuh-agent wazuh-manager wazuh-indexer wazuh-dashboard filebeat; do
    # shellcheck disable=SC2016  # ${Status} is a dpkg-query field, not a shell variable
    if dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed'; then
      apt-mark hold "$p" >/dev/null
      echo "   held: $p"
    fi
  done

  apt_q update
  apt_q full-upgrade
  apt_q autoremove --purge

  if [ -f /var/run/reboot-required ]; then
    echo "REBOOT-REQUIRED"
  fi

elif command -v dnf >/dev/null 2>&1; then
  dnf -y upgrade --refresh

else
  echo "uraich: no supported package manager" >&2
  exit 3
fi

echo "== done $(date '+%F %T %Z')"
