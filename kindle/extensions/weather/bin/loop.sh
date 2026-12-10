#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
echo $$ > "$PIDFILE"
log "started (pid $$)"
sleep 6   # let KUAL close and the home screen finish drawing first
lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null   # keep the screensaver away
lipc-set-prop com.lab126.pillow disableEnablePillow disable 2>/dev/null  # hide the top status bar
lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null           # front light to minimum
REDRAW=60       # repaint the saved image every minute (covers anything the Kindle draws on top)
last=0; n=0
while true; do
  now=$(date +%s)
  if [ $((now - last)) -ge $INTERVAL ] || [ ! -s "$IMG" ]; then
    if wifi_up && fetch; then log "updated"; else log "download failed (wifi: $(lipc-get-prop com.lab126.wifid cmState 2>/dev/null))"; fi
    last=$now
    full=yes
  fi
  if [ -s "$IMG" ]; then
    # full refresh after each download (clears ghosting), quick quiet refresh otherwise
    if [ "$full" = yes ]; then eips -f -g "$IMG" >/dev/null 2>&1; else eips -g "$IMG" >/dev/null 2>&1; fi
    full=no
  fi
  n=$((n+1))
  [ $((n % 60)) -eq 0 ] && [ "$(wc -l < "$LOG")" -gt 500 ] && tail -n 200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  sleep $REDRAW
done
