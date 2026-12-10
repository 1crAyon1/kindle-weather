#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
[ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
log "start pressed"
# Fully detach from KUAL so the loop keeps running after KUAL closes.
if which setsid >/dev/null 2>&1; then
  setsid /bin/sh "$DIR/bin/loop.sh" </dev/null >/dev/null 2>&1 &
else
  ( nohup /bin/sh "$DIR/bin/loop.sh" </dev/null >/dev/null 2>&1 & )
fi
