# Settings and helpers shared by every script. Target: Kindle Paperwhite 1,
# firmware 5.4.4, BusyBox 1.17 (no "command -v", no "grep -E").
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:$PATH

# ---- settings ----
STAY_AWAKE=no     # yes = never sleep, Wi-Fi link never drops, but only days per charge
URL=https://raw.githubusercontent.com/1crAyon1/kindle-weather/image/weather.png
# Wi-Fi name on line 1, password on line 2. Lives outside this folder so that
# updating the folder keeps it. It is never uploaded anywhere.
WIFI_FILE=/mnt/us/weather-wifi.txt
# Update times, in minutes after midnight:
# 4:50-7:50 am every 20 min, 8:00 am-9:00 pm every 30 min, nothing overnight.
schedule() {
  m=290; while [ $m -le 470 ];  do echo $m; m=$((m+20)); done
  m=480; while [ $m -le 1260 ]; do echo $m; m=$((m+30)); done
}

# ---- paths ----
DIR=/mnt/us/extensions/weather
IMG=$DIR/weather.png
LOG=$DIR/weather.log
RESUME=$DIR/resume            # present = start the station after the next boot
LAST_REBOOT=$DIR/last_reboot  # time of the last self-restart; cleared by a good update
PIDFILE=/var/tmp/weather.pid
BOOT_JOB=/etc/upstart/weather.conf
RTC=/sys/devices/platform/mxc_rtc.0/wakeup_enable
LIGHT=/sys/devices/system/fl_tps6116x/fl_tps6116x0/fl_intensity
POWER=/sys/power/state

# ---- small helpers ----
log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }
say() { eips 0 38 "                                               " >/dev/null 2>&1; eips 1 38 "$*" >/dev/null 2>&1; }
battery() { gasgauge-info -c 2>/dev/null | tr -dc '0-9'; }

stop_station() {
  [ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null
  rm -f "$PIDFILE"
}

# Run detached, so the station outlives the menu or boot job that started it.
launch_station() {
  if which setsid >/dev/null 2>&1; then
    setsid /bin/sh "$DIR/bin/station.sh" </dev/null >/dev/null 2>&1 &
  else
    ( nohup /bin/sh "$DIR/bin/station.sh" </dev/null >/dev/null 2>&1 & )
  fi
}

restart_kindle() { sync; reboot; sleep 60; reboot -f; }

# ---- light ----
# On this model level 0 in the Kindle's own setting is still a dim glow, so the
# LED driver is also switched off directly.
light_off() {
  lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null
  [ -e "$LIGHT" ] && echo -n 0 > "$LIGHT"
}

# ---- Wi-Fi ----
wifi_state() { lipc-get-prop com.lab126.wifid cmState 2>/dev/null; }

saved_networks() { lipc-get-prop com.lab126.wifid profileCount 2>/dev/null; }

wifi_info() {
  echo "state=$(wifi_state) saved=$(saved_networks) $(wpa_cli -i wlan0 status 2>/dev/null | grep wpa_state)"
}

# The Kindle deletes its saved network after a few failed joins. Put it back.
# $1 = 1: password hashed by wpa_passphrase (older firmware wants this),
# $1 = 2: password as typed.
repair_wifi() {
  [ -s "$WIFI_FILE" ] || { log "wifi: saved network is gone and weather-wifi.txt is missing"; return 1; }
  ssid=$(sed -n 1p "$WIFI_FILE" | tr -d '\r')
  pass=$(sed -n 2p "$WIFI_FILE" | tr -d '\r')
  key=
  [ "$1" = 1 ] && key=$(wpa_passphrase "$ssid" "$pass" 2>/dev/null | sed -n 's/^[[:space:]]*psk=//p')
  [ -z "$key" ] && key=$pass
  log "wifi: adding the network again (method $1)"
  printf '{essid="%s", smethod="wpa2", secured="yes", psk="%s"}\n' "$ssid" "$key" |
    lipc-hash-prop com.lab126.wifid createProfile >/dev/null 2>&1
  added=$?
  lipc-set-prop com.lab126.wifid cmConnect "$ssid" 2>/dev/null ||
    lipc-set-prop com.lab126.cmd ensureConnection "wifi:$ssid" 2>/dev/null
  log "wifi: add=$added connect=$? key length ${#key}, $(wifi_info)"
}

# Get a new image. Returns 0 = done, 1 = network problem, 2 = server problem.
# -k: this Kindle's certificate list is too old to check any current website.
refresh() {
  lost=0; repairs=0; start=$(date +%s); deadline=$((start + 60))
  while [ "$(date +%s)" -lt $deadline ]; do
    state=$(wifi_state)
    if [ "$state" = CONNECTED ]; then
      err=$(curl -k -sS -f --connect-timeout 15 --max-time 45 -o "$IMG.tmp" "$URL" 2>&1); rc=$?
      if [ $rc -eq 0 ] && [ -s "$IMG.tmp" ]; then mv -f "$IMG.tmp" "$IMG"; return 0; fi
      log "download: curl $rc $err"
      [ $rc -eq 22 ] && return 2
      sleep 3
    elif [ $repairs -eq 0 ]; then
      # No saved network (count 0), or idle for 10 seconds (READY).
      if [ "$(saved_networks)" = 0 ]; then lost=$((lost+3))
      elif [ "$state" = READY ]; then lost=$((lost+1))
      else lost=0; fi
      if [ $lost -ge 5 ]; then
        repairs=1; start=$(date +%s); repair_wifi 1 && deadline=$((start + 90))
      fi
    elif [ $repairs -eq 1 ] && [ $(( $(date +%s) - start )) -ge 40 ]; then
      repairs=2; repair_wifi 2
    fi
    sleep 2
  done
  log "wifi: no connection ($(wifi_info))"
  return 1
}

# ---- system changes (undone by restore.sh) ----
install_system() {
  mntroot rw >/dev/null 2>&1
  # Block Amazon updates, which would remove the jailbreak.
  for f in /usr/bin/otaupd /usr/bin/otav3; do [ -e "$f" ] && mv "$f" "$f.bak"; done
  cat > "$BOOT_JOB" <<JOB
# Weather station: resumes after a restart it asked for itself (see boot.sh).
start on framework_ready or started framework
task
exec /bin/sh $DIR/bin/boot.sh
JOB
  mntroot ro >/dev/null 2>&1
  [ -s "$BOOT_JOB" ] || log "could not install the start-up job"
}

remove_system() {
  mntroot rw >/dev/null 2>&1
  for f in /usr/bin/otaupd /usr/bin/otav3; do [ -e "$f.bak" ] && mv "$f.bak" "$f"; done
  rm -f "$BOOT_JOB"
  mntroot ro >/dev/null 2>&1
}
