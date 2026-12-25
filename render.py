"""Render a weather dashboard PNG for a Kindle Paperwhite 1 (EY21, 758x1024).

Data comes from the free US National Weather Service API (no key needed).
Run:  python render.py            -> fetches live data, writes site/weather.png
      python render.py --sample   -> uses built-in sample data (offline test)
"""
import json
import math
import os
import sys
import urllib.request
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

# ---- Settings (override with environment variables in the workflow) ----
LAT = float(os.environ.get("LAT", "35.2271"))
LON = float(os.environ.get("LON", "-80.8431"))
PLACE = os.environ.get("PLACE", "Charlotte, NC")
TZ = ZoneInfo(os.environ.get("TZ_NAME", "America/New_York"))
W, H = 758, 1024  # Paperwhite 1 screen, portrait
UA = {"User-Agent": "kindle-weather (github.com)", "Accept": "application/geo+json"}
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "site", "weather.png")


def font(size, bold=False, condensed=False):
    name = "DejaVuSans-Bold.ttf" if bold else ("DejaVuSansCondensed.ttf" if condensed else "DejaVuSans.ttf")
    return ImageFont.truetype(os.path.join(HERE, "fonts", name), size)


# ---------------------------------------------------------------- data
def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def c_to_f(c):
    return None if c is None else c * 9 / 5 + 32


def fetch():
    pt = get(f"https://api.weather.gov/points/{LAT:.4f},{LON:.4f}")["properties"]
    daily = get(pt["forecast"])["properties"]["periods"]
    hourly = get(pt["forecastHourly"])["properties"]["periods"]
    current = None
    try:
        stations = get(pt["observationStations"])["features"]
        obs = get(stations[0]["id"] + "/observations/latest")["properties"]
        current = {
            "temp": c_to_f(obs["temperature"]["value"]),
            "text": obs.get("textDescription") or "",
            "humidity": obs["relativeHumidity"]["value"],
            "wind_mph": None if obs["windSpeed"]["value"] is None else obs["windSpeed"]["value"] * 0.621371,
        }
    except Exception as e:  # observations are sometimes missing; fall back to hourly
        print("observation fetch failed:", e, file=sys.stderr)
    if not current or current["temp"] is None or not current["text"]:
        h0 = hourly[0]
        current = {"temp": h0["temperature"], "text": h0["shortForecast"],
                   "humidity": (h0.get("relativeHumidity") or {}).get("value"), "wind_mph": None}
    return current, hourly, daily


def sample():
    """Made-up data in the service's format, starting last hour and with an overnight period first."""
    start = datetime.now(TZ).replace(minute=0, second=0, microsecond=0) - timedelta(hours=1)
    texts = ["Sunny", "Mostly Sunny then Slight Chance Light Rain", "Chance Rain Showers", "Clear",
             "Snow Showers", "Cloudy", "Thunderstorms", "Fog"]

    def period(t, i, day, name=""):
        return {"startTime": t.isoformat(), "name": name, "isDaytime": day, "temperature": 48 + i % 7,
                "shortForecast": texts[i % 8], "probabilityOfPrecipitation": {"value": i * 10 % 70}}

    hours = [start + timedelta(hours=i) for i in range(14)]
    hourly = [period(t, i, 7 <= t.hour < 18) for i, t in enumerate(hours)]
    daily = [period(start, 0, False, "Overnight")]
    for n in range(5):
        t = start.replace(hour=6) + timedelta(days=n)
        daily.append(period(t, 2 * n + 1, True, t.strftime("%A")))
        daily.append(period(t.replace(hour=18), 2 * n + 2, False, t.strftime("%A Night")))
    return {"temp": 51.4, "text": "Partly Cloudy", "humidity": 62, "wind_mph": 7.5}, hourly, daily


# ---------------------------------------------------------------- icons
def kind(text, day=True):
    t = text.lower()
    if "thunder" in t: return "storm"
    if "snow" in t or "sleet" in t or "flurr" in t: return "snow"
    if "rain" in t or "shower" in t or "drizzle" in t: return "rain"
    if "fog" in t or "haze" in t or "mist" in t: return "fog"
    if "partly" in t or "mostly sunny" in t or "mostly clear" in t: return "partly" if day else "partly_night"
    if "cloud" in t or "overcast" in t: return "cloud"
    return "sun" if day else "moon"


def draw_icon(img, kind_, cx, cy, s):
    """Simple line-art weather icons. s = overall size in px."""
    d = ImageDraw.Draw(img)
    lw = max(2, s // 18)
    def sun(x, y, r):
        d.ellipse([x - r, y - r, x + r, y + r], outline=0, width=lw)
        for a in range(0, 360, 45):
            ra = math.radians(a)
            d.line([x + math.cos(ra) * r * 1.35, y + math.sin(ra) * r * 1.35,
                    x + math.cos(ra) * r * 1.75, y + math.sin(ra) * r * 1.75], fill=0, width=lw)
    def moon(x, y, r):
        d.ellipse([x - r, y - r, x + r, y + r], fill=0)
        d.ellipse([x - r * 0.4, y - r * 1.1, x + r * 1.4, y + r * 0.7], fill=255)
    def cloud(x, y, w):
        # Build the cloud shape as a mask, then draw only its outline (clean joins).
        h = w * 0.45
        parts = [(x - w * .30, y, w * .22), (x - w * .05, y - h * .35, w * .28), (x + w * .25, y - h * .05, w * .22)]
        mask = Image.new("L", img.size, 0)
        md = ImageDraw.Draw(mask)
        for px, py, r in parts:
            md.ellipse([px - r, py - r, px + r, py + r], fill=255)
        md.rounded_rectangle([x - w * .5, y - h * .05, x + w * .48, y + h * .5], radius=h * .25, fill=255)
        inner = mask.filter(ImageFilter.MinFilter(2 * lw + 1))
        img.paste(255, mask=mask)          # clear anything underneath (e.g. sun rays)
        ring = ImageChops.subtract(mask, inner)
        img.paste(0, mask=ring)
    if kind_ == "sun":
        sun(cx, cy, s * .22)
    elif kind_ == "moon":
        moon(cx, cy, s * .28)
    elif kind_ in ("partly", "partly_night"):
        (sun if kind_ == "partly" else moon)(cx - s * .15, cy - s * .15, s * .17)
        cloud(cx + s * .08, cy + s * .12, s * .7)
    else:
        cloud(cx, cy - s * .08, s * .85)
        base = cy + s * .22
        if kind_ == "rain":
            for i in (-1, 0, 1):
                x = cx + i * s * .2
                d.line([x, base, x - s * .06, base + s * .2], fill=0, width=lw)
        elif kind_ == "snow":
            for i in (-1, 0, 1):
                x, y = cx + i * s * .2, base + s * .12
                for a in (0, 60, 120):
                    ra = math.radians(a)
                    d.line([x - math.cos(ra) * s * .07, y - math.sin(ra) * s * .07,
                            x + math.cos(ra) * s * .07, y + math.sin(ra) * s * .07], fill=0, width=max(2, lw - 1))
        elif kind_ == "storm":
            x = cx
            d.polygon([(x, base - s * .05), (x - s * .1, base + s * .14), (x, base + s * .14),
                       (x - s * .06, base + s * .32), (x + s * .12, base + s * .08), (x + s * .02, base + s * .08),
                       (x + s * .08, base - s * .05)], fill=0)
        elif kind_ == "fog":
            for i in range(3):
                y = base + i * s * .09
                d.line([cx - s * .35, y, cx + s * .35, y], fill=0, width=lw)


# ---------------------------------------------------------------- layout
def when(period):
    return datetime.fromisoformat(period["startTime"]).astimezone(TZ)


def fit(d, text, f, maxw):
    """Shorten text to maxw pixels at a word boundary, without a dangling "then Slight"."""
    words = text.split()
    if d.textlength(text, font=f) > maxw:
        while words and d.textlength(" ".join(words), font=f) > maxw:
            words.pop()
        while words and words[-1] in ("then", "and", "Slight", "Chance"):
            words.pop()
    return " ".join(words) or text[:10]


def center(d, x0, x1, y0, text, f, fill=0):
    """Draw text centred between x0 and x1."""
    tw = d.textlength(text, font=f)
    d.text(((x0 + x1 - tw) / 2, y0), text, font=f, fill=fill)


def render(current, hourly, daily):
    img = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(img)
    now = datetime.now(TZ)
    M = 36  # margin
    # The service can lag: drop hours and days that are already over.
    hourly = [h for h in hourly if when(h) + timedelta(hours=1) > now] or hourly

    # Header: date + place
    d.text((M, 30), now.strftime("%A, %B %-d"), font=font(40, bold=True), fill=0)
    d.text((M, 82), PLACE, font=font(26), fill=80)
    upd = "Updated " + now.strftime("%-I:%M %p")
    d.text((W - M - d.textlength(upd, font=font(22)), 90), upd, font=font(22), fill=80)
    d.line([M, 130, W - M, 130], fill=0, width=3)

    # Current conditions
    is_day = hourly[0].get("isDaytime", True)
    draw_icon(img, kind(current["text"], is_day), 165, 255, 230)
    temp = f"{round(current['temp'])}°"
    d.text((330, 150), temp, font=font(150, bold=True), fill=0)
    d.text((335, 320), fit(d, current["text"], font(30), W - 335 - 36), font=font(30), fill=0)
    high = next((p for p in daily if p["isDaytime"] and when(p).date() == now.date()), None)
    low = next(p for p in daily if not p["isDaytime"])
    hi_lo = f"High {high['temperature']}°  Low {low['temperature']}°" if high else f"Low tonight {low['temperature']}°"
    extra = []
    if current.get("humidity") is not None: extra.append(f"Humidity {round(current['humidity'])}%")
    if current.get("wind_mph") is not None: extra.append(f"Wind {round(current['wind_mph'])} mph")
    d.text((335, 362), hi_lo, font=font(26), fill=0)
    if extra: d.text((335, 398), "   ".join(extra), font=font(24), fill=60)
    d.line([M, 450, W - M, 450], fill=0, width=2)

    # Hourly strip: next 6 entries, every 2 hours
    d.text((M, 462), "NEXT 12 HOURS", font=font(20, bold=True), fill=60)
    hrs = hourly[0:12:2]
    colw = (W - 2 * M) / len(hrs)
    for i, h in enumerate(hrs):
        x0 = M + i * colw
        center(d, x0, x0 + colw, 495, when(h).strftime("%-I%p").lower(), font(22))
        draw_icon(img, kind(h["shortForecast"], h.get("isDaytime", True)), x0 + colw / 2, 565, 72)
        center(d, x0, x0 + colw, 610, f"{h['temperature']}°", font(30, bold=True))
        pop = (h.get("probabilityOfPrecipitation") or {}).get("value") or 0
        if pop >= 20: center(d, x0, x0 + colw, 648, f"{pop}%", font(20), fill=60)
    d.line([M, 685, W - M, 685], fill=0, width=2)

    # Next 3 days
    days = []
    for i, p in enumerate(daily):
        if p["isDaytime"] and when(p).date() > now.date():
            days.append((p, daily[i + 1]["temperature"] if i + 1 < len(daily) else None))
    days = days[:3]
    colw = (W - 2 * M) / max(1, len(days))
    for i, (p, low) in enumerate(days):
        x0 = M + i * colw
        center(d, x0, x0 + colw, 700, p["name"][:9], font(26, bold=True))
        draw_icon(img, kind(p["shortForecast"]), x0 + colw / 2, 800, 120)
        hl = f"{p['temperature']}° / {low}°" if low is not None else f"{p['temperature']}°"
        center(d, x0, x0 + colw, 868, hl, font(30, bold=True))
        center(d, x0, x0 + colw, 910, fit(d, p["shortForecast"], font(20, condensed=True), colw - 12), font(20, condensed=True), fill=60)
        pop = (p.get("probabilityOfPrecipitation") or {}).get("value") or 0
        if pop: center(d, x0, x0 + colw, 938, f"Rain {pop}%", font(20), fill=60)
        if i: d.line([x0, 705, x0, 965], fill=160, width=1)

    d.text((M, H - 40), "Data: National Weather Service", font=font(16), fill=120)

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", OUT)


if __name__ == "__main__":
    data = sample() if "--sample" in sys.argv else fetch()
    render(*data)
