#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
# Stop any copy that is already running, then start fresh in the background.
[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
sleep 2   # let KUAL close before drawing
nohup /bin/sh "$DIR/bin/loop.sh" >/dev/null 2>&1 &
