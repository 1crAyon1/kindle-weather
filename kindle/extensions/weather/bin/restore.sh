#!/bin/sh
# Undo everything the weather station changed, then restart as a normal Kindle.
. /mnt/us/extensions/weather/bin/common.sh
say "Restoring e-reader..."
[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
rm -f "$PIDFILE"
# allow Amazon updates again
mntroot rw >/dev/null 2>&1
for f in /usr/bin/otaupd /usr/bin/otav3; do [ -e "$f.bak" ] && mv "$f.bak" "$f"; done
mntroot ro >/dev/null 2>&1
# screensaver, status bar, front light, CPU back to normal
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
lipc-set-prop com.lab126.pillow disableEnablePillow enable 2>/dev/null
lipc-set-prop com.lab126.powerd flIntensity 12 2>/dev/null
echo ondemand > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null
log "restored to e-reader"
say "Done. Restarting..."
sleep 3
sync
reboot
