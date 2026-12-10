#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
echo $$ > "$PIDFILE"
log "started"
lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null   # keep the screensaver away
lipc-set-prop com.lab126.pillow disableEnablePillow disable 2>/dev/null  # hide the top status bar
lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null           # front light to minimum
n=0
while true; do
  if wifi_up && fetch; then
    log "updated"
  else
    log "download failed (wifi: $(lipc-get-prop com.lab126.wifid cmState 2>/dev/null))"
  fi
  if [ -s "$IMG" ]; then
    # Full refresh (clears ghosting) every 6th update, quick refresh otherwise.
    if [ $((n % 6)) -eq 0 ]; then eips -f -g "$IMG" >/dev/null 2>&1; else eips -g "$IMG" >/dev/null 2>&1; fi
    n=$((n+1))
  fi
  # keep the log small
  [ "$(wc -l < "$LOG")" -gt 500 ] && tail -n 200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  sleep $INTERVAL
done
