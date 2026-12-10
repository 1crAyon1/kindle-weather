#!/bin/sh
# Check that the Kindle can wake itself from deep sleep (2 minutes).
. /mnt/us/extensions/weather/bin/common.sh
say "Sleep test: 2 min. Don't touch."
sleep 3
t0=$(date +%s)
m=$(arm_rtc 120)
log "sleep test: method $m"
if [ "$m" = none ]; then say "FAIL: no wake timer found"; exit 0; fi
sync
echo mem > /sys/power/state 2>/dev/null
t1=$(date +%s)
log "sleep test: woke after $((t1 - t0))s"
say "Woke after $((t1 - t0))s ($m). Report this."
