#!/bin/sh
# The weather station: wake, download, draw, sleep, repeat.
# The Wi-Fi radio is never switched off or toggled here: doing that around
# sleep is what made the Kindle forget the network.
. /mnt/us/extensions/weather/bin/common.sh

# Seconds until the next scheduled update.
next_wait() {
  h=$(date +%H); mi=$(date +%M); se=$(date +%S)
  now=$(( ${h#0}*3600 + ${mi#0}*60 + ${se#0} ))
  for m in $(schedule); do
    [ $((m*60)) -gt $((now+30)) ] && { echo $((m*60 - now)); return; }
  done
  echo $(( 86400 - now + 290*60 ))
}

# Sleep $1 seconds. Returns early if the power button wakes the Kindle.
nap() {
  end=$(( $(date +%s) + $1 )); refused=no
  log "sleep ${1}s, battery $(battery)"
  sync
  while :; do
    start=$(date +%s); left=$((end - start))
    [ $left -le 0 ] && return
    if [ "$STAY_AWAKE" = yes ] || [ $left -lt 20 ]; then sleep $left; return; fi
    # Never suspend without a wake-up alarm set.
    echo -n $left > "$RTC" || { log "wake-up alarm failed, staying awake"; sleep $left; return; }
    echo mem > "$POWER"
    [ $(( $(date +%s) - start )) -ge 5 ] && return
    [ $refused = no ] && log "deep sleep refused, retrying every minute"
    refused=yes; sleep 60
  done
}

draw() {   # $1 = status text, bottom right (screen is 47 characters wide)
  if [ -s "$IMG" ]; then
    if [ $((n % 4)) -eq 0 ]; then eips -f -g "$IMG" >/dev/null 2>&1; else eips -g "$IMG" >/dev/null 2>&1; fi
  fi
  eips $((46 - ${#1})) 41 "$1" >/dev/null 2>&1
  n=$((n+1))
}

may_restart() {   # at most one self-restart per 6 hours unless an update worked since
  [ -s "$LAST_REBOOT" ] || return 0
  [ $(( $(date +%s) - $(cat "$LAST_REBOOT") )) -ge 21600 ]
}

echo $$ > "$PIDFILE"
log "station started, $(wifi_info)"
lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null
# Let the normal Kindle software finish starting and join Wi-Fi, then stop it.
sleep 10
i=0; while [ "$(wifi_state)" != CONNECTED ] && [ $i -lt 45 ]; do sleep 2; i=$((i+1)); done
trap '' TERM   # stopping the Kindle software can signal this script too
stop lab126_gui >/dev/null 2>&1
stop framework >/dev/null 2>&1
sleep 5
trap - TERM

n=0; fails=0
while true; do
  light_off
  refresh; result=$?
  b=$(battery)
  if [ $result -eq 0 ]; then
    log "updated"
    fails=0; rm -f "$LAST_REBOOT"
    if [ "${b:-100}" -le 10 ]; then draw "CHARGE ME - $b pct"; else draw "Battery $b pct"; fi
  else
    draw "No update since $(date -r "$IMG" '+%a %H:%M' 2>/dev/null)"
  fi
  [ "$(wc -l < "$LOG")" -gt 1000 ] && tail -n 600 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  light_off

  wait=$(next_wait)
  if [ $result -eq 1 ]; then
    fails=$((fails+1))
    if [ $fails -ge 2 ] && may_restart; then
      log "still no Wi-Fi: restarting the Kindle"
      date +%s > "$LAST_REBOOT"; touch "$RESUME"
      restart_kindle
    fi
    [ $fails -eq 1 ] && [ $wait -gt 300 ] && wait=300   # first failure: try again soon
  fi
  nap $wait
done
