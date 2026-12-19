#!/bin/sh
# Battery-saver weather station: stop the Kindle UI, then repeat
# wake -> Wi-Fi -> download -> draw -> deep sleep.
. /mnt/us/extensions/weather/bin/common.sh
echo $$ > "$PIDFILE"
log "battery mode started"
sleep 5
# Shut down the Kindle reading software (several methods; firmware versions differ)
stop framework >/dev/null 2>&1
/etc/init.d/framework stop >/dev/null 2>&1
stop lab126_gui >/dev/null 2>&1
sleep 5
if pidof cvm >/dev/null 2>&1; then log "WARNING: reading software still running (cvm)"; else log "reading software stopped"; fi
lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null
lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null
echo powersave > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null
n=0
while true; do
  log "awake, battery $(battery)%"
  lipc-set-prop com.lab126.pillow disableEnablePillow disable 2>/dev/null   # hide status bar if UI is up
  if wifi_up && fetch; then log "updated"; else log "download failed"; fi
  if [ -s "$IMG" ]; then
    # full refresh every 4th draw keeps the e-ink clean
    if [ $((n % 4)) -eq 0 ]; then eips -f -g "$IMG" >/dev/null 2>&1; else eips -g "$IMG" >/dev/null 2>&1; fi
    b=$(battery)
    if [ -n "$b" ] && [ "$b" -le 10 ]; then msg="Battery $b pct - CHARGE ME"; else msg="Battery $b pct"; fi
    eips 33 41 "$msg" >/dev/null 2>&1
  fi
  n=$((n+1))
  [ "$(wc -l < "$LOG")" -gt 500 ] && tail -n 200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  lipc-set-prop com.lab126.cmd wirelessEnable 0 2>/dev/null   # radio off while asleep
  sleep 3
  deep_sleep "$(next_wait)"
done
