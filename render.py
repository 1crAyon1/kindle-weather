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
from datetime import datetime
from zoneinfo import ZoneInfo

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

# ---- Settings (override with environment variables in the workflow) ----
LAT = float(os.environ.get("LAT", "35.2271"))
LON = float(os.environ.get("LON", "-80.8431"))
PLACE = os.environ.get("PLACE", "Charlotte, NC")
TZ = ZoneInfo(os.environ.get("TZ_NAME", "America/New_York"))
W, H = 758, 1024  # Paperwhite 1 screen, portrait
OUT = os.path.join(os.path.dirname(__file__), "site", "weather.png")
UA = {"User-Agent": "kindle-weather (github.com)", "Accept": "application/geo+json"}

HERE = os.path.dirname(os.path.abspath(__file__))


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
    if not current or current["temp"] is None:
        h0 = hourly[0]
        current = {"temp": h0["temperature"], "text": h0["shortForecast"],
                   "humidity": (h0.get("relativeHumidity") or {}).get("value"), "wind_mph": None}
    return current, hourly, daily


def sample():
    now = datetime.now(TZ).replace(minute=0, second=0, microsecond=0)
    hourly = []
    for i in range(12):
        t = now.replace(hour=(now.hour + i) % 24)
        hourly.append({"startTime": t.isoformat(), "temperature": 48 + int(6 * math.sin(i / 3)),
                       "shortForecast": ["Sunny", "Partly Cloudy", "Chance Rain Showers"][i % 3],
                       "probabilityOfPrecipitation": {"value": [0, 10, 40][i % 3]}, "isDaytime": True})
    names = ["Today", "Tonight", "Thursday", "Thursday Night", "Friday", "Friday Night",
             "Saturday", "Saturday Night", "Sunday", "Sunday Night"]
    fc = ["Sunny", "Mostly Clear", "Rain Showers Likely", "Chance Rain", "Partly Sunny",
          "Clear", "Snow Showers", "Cloudy", "Thunderstorms", "Fog"]
    daily = [{"name": n, "temperature": 55 - i, "isDaytime": i % 2 == 0, "shortForecast": f,
              "probabilityOfPrecipitation": {"value": (i * 10) % 70}} for i, (n, f) in enumerate(zip(names, fc))]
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
def fit(d, text, f, maxw):
    """Shorten text at word boundaries so it fits maxw pixels."""
    words = text.split()
    while words and d.textlength(" ".join(words), font=f) > maxw:
        words.pop()
    return " ".join(words) or text[:10]


def center(d, xy_box, text, f, fill=0):
    x0, y0, x1, y1 = xy_box
    tw = d.textlength(text, font=f)
    d.text(((x0 + x1 - tw) / 2, y0), text, font=f, fill=fill)


def render(current, hourly, daily, path=OUT):
    img = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(img)
    now = datetime.now(TZ)
    M = 36  # margin

    # Header: date + place
    d.text((M, 30), now.strftime("%A, %B %-d"), font=font(40, bold=True), fill=0)
    d.text((M, 82), PLACE, font=font(26), fill=80)
    upd = "Updated " + now.strftime("%-I:%M %p")
    d.text((W - M - d.textlength(upd, font=font(22)), 90), upd, font=font(22), fill=80)
    d.line([M, 130, W - M, 130], fill=0, width=3)

    # Current conditions
    is_day = 6 <= now.hour < 18
    draw_icon(img, kind(current["text"], is_day), 165, 255, 230)
    temp = f"{round(current['temp'])}°"
    d.text((330, 150), temp, font=font(150, bold=True), fill=0)
    d.text((335, 320), fit(d, current["text"], font(30), W - 335 - 36), font=font(30), fill=0)
    today = next((p for p in daily if p["isDaytime"]), daily[0])
    tonight = next((p for p in daily if not p["isDaytime"]), daily[-1])
    bits = [f"High {today['temperature']}°  Low {tonight['temperature']}°"]
    extra = []
    if current.get("humidity") is not None: extra.append(f"Humidity {round(current['humidity'])}%")
    if current.get("wind_mph") is not None: extra.append(f"Wind {round(current['wind_mph'])} mph")
    d.text((335, 362), bits[0], font=font(26), fill=0)
    if extra: d.text((335, 398), "   ".join(extra), font=font(24), fill=60)
    d.line([M, 450, W - M, 450], fill=0, width=2)

    # Hourly strip: next 6 entries, every 2 hours
    d.text((M, 462), "NEXT 12 HOURS", font=font(20, bold=True), fill=60)
    hrs = hourly[0:12:2][:6]
    colw = (W - 2 * M) / len(hrs)
    for i, h in enumerate(hrs):
        x0 = M + i * colw
        t = datetime.fromisoformat(h["startTime"]).astimezone(TZ)
        center(d, (x0, 495, x0 + colw, 0), t.strftime("%-I%p").lower(), font(22))
        draw_icon(img, kind(h["shortForecast"], h.get("isDaytime", True)), x0 + colw / 2, 565, 72)
        center(d, (x0, 610, x0 + colw, 0), f"{h['temperature']}°", font(30, bold=True))
        pop = (h.get("probabilityOfPrecipitation") or {}).get("value") or 0
        if pop >= 20: center(d, (x0, 648, x0 + colw, 0), f"{pop}%", font(20), fill=60)
    d.line([M, 685, W - M, 685], fill=0, width=2)

    # 3-day outlook (skip today's periods)
    days = []
    for i, p in enumerate(daily):
        if p["isDaytime"] and i > 0:
            low = daily[i + 1]["temperature"] if i + 1 < len(daily) else None
            days.append((p, low))
        if len(days) == 3: break
    colw = (W - 2 * M) / max(1, len(days))
    for i, (p, low) in enumerate(days):
        x0 = M + i * colw
        center(d, (x0, 700, x0 + colw, 0), p["name"][:9], font(26, bold=True))
        draw_icon(img, kind(p["shortForecast"]), x0 + colw / 2, 800, 120)
        hl = f"{p['temperature']}° / {low}°" if low is not None else f"{p['temperature']}°"
        center(d, (x0, 868, x0 + colw, 0), hl, font(30, bold=True))
        center(d, (x0, 910, x0 + colw, 0), fit(d, p["shortForecast"], font(20, condensed=True), colw - 12), font(20, condensed=True), fill=60)
        pop = (p.get("probabilityOfPrecipitation") or {}).get("value") or 0
        if pop: center(d, (x0, 938, x0 + colw, 0), f"Rain {pop}%", font(20), fill=60)
        if i: d.line([x0, 705, x0, 965], fill=160, width=1)

    d.text((M, H - 40), "Data: National Weather Service", font=font(16), fill=120)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print("wrote", path)


if __name__ == "__main__":
    data = sample() if "--sample" in sys.argv else fetch()
    render(*data)
