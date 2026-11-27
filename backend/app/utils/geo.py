from decimal import Decimal
from math import asin, cos, radians, sin, sqrt

EARTH_KM = 6371.0088
# Straight-line distance is shorter than the road; used for fee and ETA estimates without a maps API.
ROAD_FACTOR = 1.3
CITY_KMH = 22.0


def haversine_km(lat1, lon1, lat2, lon2) -> float | None:
    if None in (lat1, lon1, lat2, lon2):
        return None
    p1, p2 = radians(float(lat1)), radians(float(lat2))
    dp, dl = p2 - p1, radians(float(lon2) - float(lon1))
    a = sin(dp / 2) ** 2 + cos(p1) * cos(p2) * sin(dl / 2) ** 2
    return 2 * EARTH_KM * asin(sqrt(a))


def road_km(lat1, lon1, lat2, lon2) -> Decimal | None:
    distance = haversine_km(lat1, lon1, lat2, lon2)
    return None if distance is None else Decimal(str(round(distance * ROAD_FACTOR, 2)))


def eta_minutes(km: float | Decimal | None) -> int | None:
    return None if km is None else max(1, round(float(km) / CITY_KMH * 60))
