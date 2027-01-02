#!/bin/sh
# Install the lean hooks onto a rooted LG webOS TV over SSH.
# Usage: ./install.sh <ssh-host>     e.g. ./install.sh tv   or   ./install.sh root@192.168.1.50
set -e
host=$1
[ -n "$host" ] || { echo "usage: $0 <ssh-host>" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)

ssh "$host" 'test -d /var/lib/webosbrew/init.d' </dev/null ||
  { echo "no /var/lib/webosbrew/init.d: rooted TV with Homebrew Channel required" >&2; exit 1; }

for h in 70-no-preload 71-no-telemetry 72-cleantv-lean 73-autoclose 74-dns-fix; do
  scp -q "$here/hooks/$h" "$host:/var/lib/webosbrew/init.d/$h"
  ssh "$host" "chmod 755 /var/lib/webosbrew/init.d/$h; sh /var/lib/webosbrew/init.d/$h" </dev/null
  echo "installed + started: $h"
done
echo "done. Hooks run automatically on every boot via run-parts."
