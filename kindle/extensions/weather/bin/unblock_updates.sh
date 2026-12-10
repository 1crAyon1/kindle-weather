#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
mntroot rw >/dev/null 2>&1
for f in /usr/bin/otaupd /usr/bin/otav3; do [ -e "$f.bak" ] && mv "$f.bak" "$f"; done
mntroot ro >/dev/null 2>&1
say "Amazon updates allowed again."; log "updates unblocked"
