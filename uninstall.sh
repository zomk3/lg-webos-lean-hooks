#!/bin/sh
# Remove the lean hooks from a rooted LG webOS TV and reboot to restore LG defaults.
# Usage: ./uninstall.sh <ssh-host>
set -e
host=$1
[ -n "$host" ] || { echo "usage: $0 <ssh-host>" >&2; exit 1; }

ssh "$host" '
  sh /var/lib/webosbrew/init.d/73-autoclose stop 2>/dev/null || true
  chattr -i "$(readlink -f /etc/resolv.conf 2>/dev/null || echo /var/lib/misc/resolv.conf)" 2>/dev/null || true
  rm -f /var/lib/webosbrew/init.d/70-no-preload \
        /var/lib/webosbrew/init.d/71-no-telemetry \
        /var/lib/webosbrew/init.d/72-cleantv-lean \
        /var/lib/webosbrew/init.d/73-autoclose \
        /var/lib/webosbrew/init.d/74-dns-fix
  echo "hooks removed; rebooting to clear bind-mounts, /run drop-ins and resolv.conf lock"
  (sleep 2; reboot) >/dev/null 2>&1 &
' </dev/null
echo "done. The TV will reboot."
