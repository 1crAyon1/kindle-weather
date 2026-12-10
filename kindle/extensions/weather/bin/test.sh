#!/bin/sh
. /mnt/us/extensions/weather/bin/common.sh
say "Testing: turning on Wi-Fi..."
if ! wifi_up; then say "FAIL: Wi-Fi not connected. Turn off Airplane Mode + join Wi-Fi."; log "test: no wifi"; exit 0; fi
say "Wi-Fi OK. Downloading image..."
if fetch; then
  say "OK: downloaded $(wc -c < "$IMG") bytes. Ready to Start."
  log "test: ok"
else
  T=none; command -v curl >/dev/null 2>&1 && T=curl
  say "FAIL: download failed (tool: $T). Tell Claude."
  log "test: download failed, tool=$T"
fi
