#!/bin/sh
# Undo everything the weather station changed and restart as a normal Kindle.
. /mnt/us/extensions/weather/bin/common.sh
say "Restoring e-reader, restarting..."
stop_station
remove_system
rm -f "$RESUME" "$LAST_REBOOT" "$WIFI_FILE"
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
lipc-set-prop com.lab126.powerd flIntensity 12 2>/dev/null
log "restored to e-reader"
sleep 2
restart_kindle
