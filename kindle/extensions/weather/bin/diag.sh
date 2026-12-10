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
  echo "--- curl HTTPS default"
  curl -k -sS -o /dev/null -w 'http code %{http_code}\n' --max-time 40 "$URL" 2>&1
  echo "--- curl HTTPS forced TLS1"
  curl -k -sS --tlsv1 -o /dev/null -w 'http code %{http_code}\n' --max-time 40 "$URL" 2>&1
  echo "--- curl HTTPS example.com"
  curl -k -sS -o /dev/null -w 'http code %{http_code}\n' --max-time 40 https://example.com 2>&1
  echo "--- curl plain HTTP github pages"
  curl -sS -o /dev/null -w 'http code %{http_code} -> %{redirect_url}\n' --max-time 40 http://1crayon1.github.io/kindle-weather/weather.png 2>&1
  echo "--- openssl handshake"
  echo | openssl s_client -connect 1crayon1.github.io:443 -servername 1crayon1.github.io 2>&1 | grep -e Protocol -e Cipher -e error -e alert -e CONNECTED -e Verify | head -12
  echo "--- curl verbose (last lines)"
  curl -k -v -s --max-time 40 -o /dev/null "$URL" 2>&1 | grep -e '^\*' -e '^< HTTP' -e 'curl:' | tail -15
} > "$OUT" 2>&1
say "Done. Plug into Mac, read diag.txt"
