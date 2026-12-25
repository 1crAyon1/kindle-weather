# Kindle weather station

A Kindle Paperwhite 1 (EY21, firmware 5.4.4, jailbroken with KUAL) showing the
weather from the free National Weather Service API.

| Part | What it does |
|---|---|
| `render.py` | Draws the 758x1024 grayscale image. Test offline: `python render.py --sample` |
| `.github/workflows/weather.yml` | Redraws every 10 minutes and pushes to the `image` branch. Location is set here |
| `kindle/extensions/weather` | KUAL menu for the Kindle. Copy into the Kindle's `extensions` folder |

Current image: https://raw.githubusercontent.com/1crAyon1/kindle-weather/image/weather.png

## Kindle scripts (`bin/`)

- `common.sh`: settings (update times, `STAY_AWAKE`), Wi-Fi repair, light, system changes
- `station.sh`: the main loop: wake, download, draw, deep sleep
- `start.sh`: restarts the Kindle and starts the station (`start.sh now` skips the restart)
- `boot.sh`: run at boot; continues only after a restart the station asked for
- `test.sh`: deletes the saved network and checks that the repair works
- `restore.sh`: undoes everything

The Wi-Fi name and password go in `weather-wifi.txt` at the top level of the
Kindle's drive (name on line 1, password on line 2). Never commit that file.

## Why Wi-Fi got stuck

After a few failed joins, which happen around deep sleep, the Kindle's Wi-Fi
service deletes the saved network (`profileCount` becomes 0, while its state shows
`READY` or `PENDING`), and no amount of retrying or toggling helps. The station
therefore never toggles the radio, adds the network back when the count is 0, and
restarts the Kindle if Wi-Fi still fails twice in a row (at most every 6 hours).
