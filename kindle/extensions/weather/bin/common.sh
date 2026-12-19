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

# Remember the network name whenever we're connected, so we can ask to rejoin it.
SSID_FILE=/mnt/us/extensions/weather/ssid.txt
save_ssid() {
  n=$(lipc-get-prop com.lab126.wifid currentEssid 2>/dev/null)
  [ -z "$n" ] && n=$(wpa_cli -i wlan0 status 2>/dev/null | sed -n 's/^ssid=//p')
  [ -n "$n" ] && echo "$n" > "$SSID_FILE"
}

wait_connected() {   # $1 = seconds
  i=0
  while [ "$(wifi_state)" != "CONNECTED" ] && [ $i -lt $(( $1 / 2 )) ]; do sleep 2; i=$((i+1)); done
  [ "$(wifi_state)" = "CONNECTED" ]
}

wifi_dump() {   # one-line snapshot of the Wi-Fi state for the log
  w=$(wpa_cli -i wlan0 status 2>/dev/null | grep -e wpa_state -e ssid= | tr '\n' ' ')
  ip=$(ifconfig wlan0 2>/dev/null | sed -n 's/.*inet addr:\([0-9.]*\).*/\1/p')
  echo "cm=$(wifi_state) $w ip=$ip"
}

wifi_up() {
  lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  if wait_connected 30; then save_ssid; sleep 2; return 0; fi
  log "wifi step 1 failed: $(wifi_dump)"

  # Step 2: ask the Wi-Fi service to join the saved network by name
  ssid=$(cat "$SSID_FILE" 2>/dev/null)
  if [ -n "$ssid" ]; then
    lipc-set-prop com.lab126.wifid cmConnect "$ssid" 2>/dev/null
    if wait_connected 30; then log "wifi recovered (rejoin $ssid)"; sleep 2; return 0; fi
  fi
  # Step 3: tell the low-level Wi-Fi client to reconnect, then get an IP address
  wpa_cli -i wlan0 reconnect >/dev/null 2>&1
  sleep 10
  udhcpc -i wlan0 -n -q -t 5 >/dev/null 2>&1
  if wait_connected 20 || ifconfig wlan0 2>/dev/null | grep -q 'inet addr'; then log "wifi recovered (wpa_cli)"; sleep 2; return 0; fi
  log "wifi step 3 failed: $(wifi_dump)"

  # Step 4: briefly start the Kindle software, which normally manages Wi-Fi
  log "starting Kindle software to reconnect Wi-Fi"
  start framework >/dev/null 2>&1 || start lab126_gui >/dev/null 2>&1 || /etc/init.d/framework start >/dev/null 2>&1
  lipc-set-prop com.lab126.cmd wirelessEnable 1 2>/dev/null
  ok=1; wait_connected 120 && ok=0
  stop framework >/dev/null 2>&1; stop lab126_gui >/dev/null 2>&1; /etc/init.d/framework stop >/dev/null 2>&1
  lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null
  if [ $ok -eq 0 ]; then save_ssid; log "wifi recovered (Kindle software)"; sleep 2; return 0; fi
  log "wifi all steps failed: $(wifi_dump)"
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
