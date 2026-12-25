#!/bin/sh
# Recreate the real failure: delete the saved network, then check that the
# station's own repair brings Wi-Fi back and downloads the image.
. /mnt/us/extensions/weather/bin/common.sh
[ -s "$WIFI_FILE" ] || { say "FAIL: weather-wifi.txt not found"; exit 0; }
say "Testing Wi-Fi repair, up to 3 min..."
log "test: before $(wifi_info)"
if [ "$(saved_networks)" != 0 ]; then
  # Security type and field names only, never the key.
  log "test: saved as $(echo '{index=(0)}' | lipc-hash-prop com.lab126.wifid profileData 2>/dev/null | tr -d '\n' |
    sed -e 's/psk *= *"[^"]*"/psk/g' -e 's/essid *= *"[^"]*"/essid/g' | sed -n 's/.*\(smethod *= *"[^"]*"\).*/\1/p')"
  lipc-set-prop com.lab126.wifid deleteProfile "$(sed -n 1p "$WIFI_FILE" | tr -d '\r')" 2>/dev/null
  sleep 3
fi
gone=$(saved_networks)
log "test: network removed, $(wifi_info)"
if ! refresh; then
  log "test: failed"; say "FAIL: see weather.log"
elif [ "$gone" = 0 ]; then
  log "test: passed"; say "PASS: Wi-Fi repaired, image downloaded"
else
  log "test: could not remove the saved network"; say "PARTIAL: download OK, repair unproven"
fi
