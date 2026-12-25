#!/bin/sh
# Recreate the real failure: delete the saved network, then check that the
# station's own repair brings Wi-Fi back and downloads the image.
. /mnt/us/extensions/weather/bin/common.sh
[ -s "$WIFI_FILE" ] || { say "FAIL: weather-wifi.txt not found"; exit 0; }
say "Testing Wi-Fi repair, up to 3 min..."
log "test: before $(wifi_info)"
before=$(lipc-get-prop com.lab126.wifid profileCount 2>/dev/null)
lipc-set-prop com.lab126.wifid deleteProfile "$(sed -n 1p "$WIFI_FILE" | tr -d '\r')" 2>/dev/null
sleep 3
after=$(lipc-get-prop com.lab126.wifid profileCount 2>/dev/null)
log "test: network removed, $(wifi_info)"
if [ "${after:-0}" -ge "${before:-0}" ]; then
  log "test: could not remove the saved network"
  repair_wifi 1; sleep 10
  if refresh; then say "PARTIAL: download OK, repair unproven"; else say "FAIL: see weather.log"; fi
elif refresh; then
  log "test: passed"; say "PASS: Wi-Fi repaired, image downloaded"
else
  log "test: failed"; say "FAIL: see weather.log"
fi
