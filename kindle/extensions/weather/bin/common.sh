# Shared settings for the weather display.
DIR=/mnt/us/extensions/weather
# Primary: refreshed every 10 min by the "Weather image loop" workflow. Backup: GitHub Pages.
URLS="https://raw.githubusercontent.com/1crAyon1/kindle-weather/image/weather.png https://1crayon1.github.io/kindle-weather/weather.png"
URL="${URLS%% *}"
IMG=/mnt/us/extensions/weather/weather.png
LOG=/mnt/us/extensions/weather/weather.log
PIDFILE=/var/tmp/weather.pid
INTERVAL=1200   # always-on mode: seconds between updates (20 min)

# Battery mode schedule (Kindle local time), as minutes after midnight:
#   4:50 am -> 7:50 am every 20 min, 8:00 am -> 9:00 pm every 30 min, nothing overnight.
schedule() {
  m=290; while [ $m -le 470 ];  do echo $m; m=$((m+20)); done
  m=480; while [ $m -le 1260 ]; do echo $m; m=$((m+30)); done
}

log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }

# Download the image. Tries curl first, then wget. -k skips certificate
# checks because this 2012 Kindle's certificate list is out of date.
fetch() {
  rm -f "$IMG.tmp"
  for u in $URLS; do
    for opt in "" "--tlsv1"; do
      err=$(/usr/bin/curl -k -sS -L -f $opt --max-time 60 -o "$IMG.tmp" "$u?t=$(date +%s)" 2>&1)
      rc=$?
      if [ $rc -eq 0 ] && [ -s "$IMG.tmp" ]; then
        mv -f "$IMG.tmp" "$IMG" && return 0
        log "fetch: download ok but could not save file"
      else
        log "fetch: curl exit $rc $opt ${u%%/kindle*}: $err"
      fi
    done
  done
  return 1
}

wifi_state() { lipc-get-prop com.lab126.wifid cmState 2>/dev/null; }

wifi_up() {
  for attempt in 1 2 3; do
    if [ $attempt -eq 3 ]; then
      log "restarting Wi-Fi service"
      restart wifid >/dev/null 2>&1 || { stop wifid >/dev/null 2>&1; sleep 2; start wifid >/dev/null 2>&1; }
      sleep 5
    fi
    lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
    i=0
    while [ "$(wifi_state)" != "CONNECTED" ] && [ $i -lt 20 ]; do sleep 2; i=$((i+1)); done
    [ "$(wifi_state)" = "CONNECTED" ] && sleep 2 && return 0
    log "wifi not connected (state: $(wifi_state)), attempt $attempt; toggling radio"
    lipc-set-prop com.lab126.cmd wirelessEnable 0 2>/dev/null; sleep 3
  done
  return 1
}

# Show a line of text near the bottom of the screen.
say() { eips 0 38 "                                                  " >/dev/null 2>&1; eips 1 38 "$*" >/dev/null 2>&1; }

battery() {
  b=$(gasgauge-info -c 2>/dev/null | tr -dc '0-9')
  [ -z "$b" ] && b=$(lipc-get-prop com.lab126.powerd battLevel 2>/dev/null)
  echo "$b"
}

# Seconds until the next scheduled update.
next_wait() {
  h=$(date +%H); h=${h#0}; mi=$(date +%M); mi=${mi#0}; se=$(date +%S); se=${se#0}
  now=$(( h*3600 + mi*60 + se ))
  for m in $(schedule); do
    t=$(( m*60 ))
    if [ $t -gt $((now + 30)) ]; then echo $((t - now)); return; fi
  done
  echo $(( 86400 - now + 290*60 ))   # first slot tomorrow (4:50 am)
}

# Arm the hardware clock to wake the Kindle in $1 seconds. Prints the method used.
arm_rtc() {
  secs=$1
  if [ -e /sys/devices/platform/mxc_rtc.0/wakeup_enable ]; then
    echo -n "$secs" > /sys/devices/platform/mxc_rtc.0/wakeup_enable && echo mxc && return 0
  fi
  for r in /sys/class/rtc/rtc1 /sys/class/rtc/rtc0; do
    if [ -e "$r/wakealarm" ]; then
      echo 0 > "$r/wakealarm"
      echo $(( $(cat "$r/since_epoch") + secs )) > "$r/wakealarm" && echo "${r##*/}" && return 0
    fi
  done
  echo none; return 1
}

# Deep sleep for $1 seconds (returns when the timer or the power button wakes it).
deep_sleep() {
  m=$(arm_rtc "$1")
  log "sleep ${1}s via $m, battery $(battery)%"
  sync
  echo mem > /sys/power/state 2>/dev/null || sleep "$1"
}
