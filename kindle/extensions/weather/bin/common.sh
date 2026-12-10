# Shared settings for the weather display.
DIR=/mnt/us/extensions/weather
URL="https://1crayon1.github.io/kindle-weather/weather.png"
IMG=/mnt/us/extensions/weather/weather.png
LOG=/mnt/us/extensions/weather/weather.log
PIDFILE=/var/tmp/weather.pid
INTERVAL=1200   # always-on mode: seconds between updates (20 min)

# Battery mode schedule
DAY_START=6        # 6 am
DAY_END=22         # 10 pm
DAY_INTERVAL=1800  # every 30 min during the day
NIGHT_INTERVAL=3600  # hourly overnight

log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }

# Download the image. Tries curl first, then wget. -k skips certificate
# checks because this 2012 Kindle's certificate list is out of date.
fetch() {
  rm -f "$IMG.tmp"
  for opt in "" "--tlsv1"; do
    err=$(/usr/bin/curl -k -sS -L -f $opt --max-time 60 -o "$IMG.tmp" "$URL?t=$(date +%s)" 2>&1)
    rc=$?
    if [ $rc -eq 0 ] && [ -s "$IMG.tmp" ]; then
      mv -f "$IMG.tmp" "$IMG" && return 0
      log "fetch: download ok but could not save file"
    else
      log "fetch: curl exit $rc $opt: $err"
    fi
  done
  return 1
}

wifi_up() {
  lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  i=0
  while [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" != "CONNECTED" ] && [ $i -lt 30 ]; do
    sleep 2; i=$((i+1))
  done
  [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" = "CONNECTED" ]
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
  h=$(date +%H); h=${h#0}
  if [ "$h" -ge $DAY_START ] && [ "$h" -lt $DAY_END ]; then echo $DAY_INTERVAL; else echo $NIGHT_INTERVAL; fi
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
