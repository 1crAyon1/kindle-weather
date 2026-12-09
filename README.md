# Kindle weather station

Turns a Kindle Paperwhite 1 (model EY21) into an e-ink weather display.

- `render.py` draws a 758×1024 grayscale PNG from free National Weather Service data.
- `.github/workflows/update.yml` runs it every 20 minutes and publishes it to GitHub Pages
  at `https://<your-username>.github.io/kindle-weather/weather.png`.
- The Kindle (jailbroken) downloads that image and shows it.

Change the location by editing `LAT`, `LON` and `PLACE` in the workflow file.
Test locally without internet: `python render.py --sample`.
