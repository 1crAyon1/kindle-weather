#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
rm -f "$PIDFILE"
lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
lipc-set-prop com.lab126.pillow disableEnablePillow enable 2>/dev/null
log "stopped"
eips -c >/dev/null 2>&1
say "Weather stopped. Press Home to return."
