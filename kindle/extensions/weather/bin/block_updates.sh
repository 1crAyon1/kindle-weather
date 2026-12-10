#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
# Rename Amazon's updater programs so the Kindle can't auto-update and
# undo the jailbreak. "Undo update block" reverses this.
mntroot rw >/dev/null 2>&1
done_any=no
for f in /usr/bin/otaupd /usr/bin/otav3; do
  if [ -e "$f" ]; then mv "$f" "$f.bak" && done_any=yes; fi
done
mntroot ro >/dev/null 2>&1
rm -f /mnt/us/update*.bin /mnt/us/*.bin.tmp* 2>/dev/null
if [ "$done_any" = yes ] || [ -e /usr/bin/otaupd.bak ] || [ -e /usr/bin/otav3.bak ]; then
  say "Amazon updates blocked."; log "updates blocked"
else
  say "Updater not found - nothing to block."; log "block: no updater found"
fi
