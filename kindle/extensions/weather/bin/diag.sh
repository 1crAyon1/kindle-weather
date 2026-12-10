#!/bin/sh
# Collect everything needed to debug a failed download into diag.txt
. /mnt/us/extensions/weather/bin/common.sh
OUT="$DIR/diag.txt"
say "Running diagnostics..."
{
  echo "=== $(date) ==="
  echo "--- firmware"; cat /etc/prettyversion.txt 2>/dev/null
  echo "--- wifi state: $(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)"
  echo "--- ip"; ifconfig wlan0 2>/dev/null | grep 'inet '
  echo "--- dns"; nslookup 1crayon1.github.io 2>&1 | tail -4
  echo "--- tools"; which curl wget openssl 2>&1
  echo "--- curl version"; curl -V 2>&1 | head -3
  echo "--- openssl version"; openssl version 2>&1
  echo "--- HTTPS test (github pages)"
  curl -k -v -s -L --max-time 40 -o /dev/null "$URL" 2>&1 | grep -E '^\*|^< HTTP|curl:' | head -25
  echo "--- HTTP test (plain, example.com)"
  curl -s -o /dev/null -w 'http code %{http_code}\n' --max-time 20 http://example.com 2>&1
  echo "--- wget HTTPS test"
  wget -q -T 30 -O /dev/null "$URL" 2>&1; echo "wget exit: $?"
} > "$OUT" 2>&1
say "Done. Plug into Mac, read diag.txt"
