from decimal import Decimal
from math import asin, cos, radians, sin, sqrt

import httpx

from app.core.config import get_settings

EARTH_KM = 6371.0088
# Straight-line distance is shorter than the road; used as fallback when OSRM is unavailable.
ROAD_FACTOR = 1.3
CITY_KMH = 22.0
OSRM_BASE_URL = "https://router.project-osrm.org/route/v1/driving"
NOMINATIM_BASE_URL = "https://nominatim.openstreetmap.org"
_HTTP_HEADERS = {"User-Agent": "StitchLink/1.0"}


def haversine_km(lat1, lon1, lat2, lon2) -> float | None:
    if None in (lat1, lon1, lat2, lon2):
        return None
    p1, p2 = radians(float(lat1)), radians(float(lat2))
    dp, dl = p2 - p1, radians(float(lon2) - float(lon1))
    a = sin(dp / 2) ** 2 + cos(p1) * cos(p2) * sin(dl / 2) ** 2
    return 2 * EARTH_KM * asin(sqrt(a))


def osrm_route(lat1, lon1, lat2, lon2) -> tuple[Decimal, int] | None:
    """Query public OSRM (OpenStreetMap) for driving distance (km) and duration (minutes)."""
    if None in (lat1, lon1, lat2, lon2):
        return None
    settings = get_settings()
    if settings.environment == "test" or settings.map_provider != "osrm":
        return None
    url = f"{OSRM_BASE_URL}/{float(lon1)},{float(lat1)};{float(lon2)},{float(lat2)}"
    try:
        res = httpx.get(url, params={"overview": "false"}, headers=_HTTP_HEADERS, timeout=3.0)
        res.raise_for_status()
        routes = res.json().get("routes") or []
        if not routes:
            return None
        km = Decimal(str(round(routes[0]["distance"] / 1000.0, 2)))
        mins = max(1, round(routes[0]["duration"] / 60.0))
        return km, mins
    except Exception:
        return None


def road_km(lat1, lon1, lat2, lon2) -> Decimal | None:
    routed = osrm_route(lat1, lon1, lat2, lon2)
    if routed is not None:
        return routed[0]
    distance = haversine_km(lat1, lon1, lat2, lon2)
    return None if distance is None else Decimal(str(round(distance * ROAD_FACTOR, 2)))


def eta_minutes(km: float | Decimal | None) -> int | None:
    return None if km is None else max(1, round(float(km) / CITY_KMH * 60))


def geocode_address(query: str) -> dict | None:
    """Geocode an address string using OpenStreetMap Nominatim."""
    if not query.strip():
        return None
    try:
        res = httpx.get(
            f"{NOMINATIM_BASE_URL}/search",
            params={"q": query, "format": "jsonv2", "limit": 1},
            headers=_HTTP_HEADERS,
            timeout=4.0,
        )
        res.raise_for_status()
        items = res.json()
        if not items:
            return None
        top = items[0]
        return {
            "lat": float(top["lat"]),
            "lng": float(top["lon"]),
            "display_name": top.get("display_name", ""),
        }
    except Exception:
        return None


def reverse_geocode(lat: float, lon: float) -> str | None:
    """Reverse-geocode coordinates to a human-readable address via Nominatim."""
    try:
        res = httpx.get(
            f"{NOMINATIM_BASE_URL}/reverse",
            params={"lat": lat, "lon": lon, "format": "jsonv2"},
            headers=_HTTP_HEADERS,
            timeout=4.0,
        )
        res.raise_for_status()
        return res.json().get("display_name")
    except Exception:
        return None
