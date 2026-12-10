# Shared settings for the weather display.
DIR=/mnt/us/extensions/weather
URL="https://1crayon1.github.io/kindle-weather/weather.png"
IMG=/mnt/us/extensions/weather/weather.png
LOG=/mnt/us/extensions/weather/weather.log
PIDFILE=/var/tmp/weather.pid
INTERVAL=1200   # seconds between updates (20 min)

log() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; }

# Download the image. Tries curl first, then wget. -k skips certificate
# checks because this 2012 Kindle's certificate list is out of date.
fetch() {
  rm -f "$IMG.tmp"
  if command -v curl >/dev/null 2>&1; then
    for opt in "" "--tlsv1"; do
      curl -k -s -L -f $opt --max-time 60 -o "$IMG.tmp" "$URL?t=$(date +%s)" && [ -s "$IMG.tmp" ] && mv "$IMG.tmp" "$IMG" && return 0
    done
  fi
  wget -q -T 60 -O "$IMG.tmp" "$URL" && [ -s "$IMG.tmp" ] && mv "$IMG.tmp" "$IMG" && return 0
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
