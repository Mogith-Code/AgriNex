"""Rain forecast from Open-Meteo, kept for one hour."""
import time

import httpx
from fastapi import HTTPException

URL = "https://api.open-meteo.com/v1/forecast"
KEEP = 3600
_cache: dict[tuple, tuple[float, dict]] = {}


def forecast(lat: float, lng: float, get=httpx.get, now=time.time) -> dict:
    # About 1 km is enough for rain, and the exact farm location is not sent out.
    key = (round(lat, 2), round(lng, 2))
    saved = _cache.get(key)
    if saved and now() - saved[0] < KEEP:
        return saved[1]
    try:
        answer = get(URL, params={"latitude": key[0], "longitude": key[1], "daily": "precipitation_sum,precipitation_probability_max", "timezone": "Asia/Colombo", "forecast_days": 7}, timeout=8)
        answer.raise_for_status()
        daily = answer.json()["daily"]
        days = [{"date": d, "rainMm": r, "chance": c} for d, r, c in zip(daily["time"], daily["precipitation_sum"], daily["precipitation_probability_max"])]
    except (httpx.HTTPError, KeyError, ValueError):
        if saved:
            return saved[1]  # an older forecast is better than none
        raise HTTPException(502, "The weather service did not answer. Please try again.")
    result = {"days": days, "totalMm": round(sum(d["rainMm"] or 0 for d in days), 1)}
    if len(_cache) > 1000:
        _cache.clear()
    _cache[key] = (now(), result)
    return result
