#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
say "Testing: turning on Wi-Fi..."
if ! wifi_up; then say "FAIL: no Wi-Fi connection"; log "test: no wifi"; exit 0; fi
say "Wi-Fi OK. Downloading image..."
if fetch; then
  say "OK: $(wc -c < "$IMG") bytes. Ready!"
  log "test: ok"
else
  say "FAIL: see weather.log"
  log "test: download failed"
fi
