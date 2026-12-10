#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
say "Testing: turning on Wi-Fi..."
if ! wifi_up; then say "FAIL: no Wi-Fi connection"; log "test: no wifi"; exit 0; fi
say "Wi-Fi OK. Downloading image..."
if fetch; then
  say "OK: $(wc -c < "$IMG") bytes. Ready!"
  log "test: ok"
else
  T=none; command -v curl >/dev/null 2>&1 && T=curl
  say "FAIL: download (tool: $T)"
  log "test: download failed, tool=$T"
fi
