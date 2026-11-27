"""Fixed-window rate limiter: Redis when configured, process memory otherwise."""

import threading
import time
from functools import lru_cache

import redis
from fastapi import Depends, Request

from app.core.config import get_settings
from app.core.errors import TooManyRequests


class MemoryCounter:
    def __init__(self) -> None:
        self._windows: dict[str, tuple[int, float]] = {}
        self._lock = threading.Lock()

    def hit(self, key: str, window: int) -> int:
        now = time.monotonic()
        with self._lock:
            if len(self._windows) > 10_000:
                self._windows = {k: v for k, v in self._windows.items() if v[1] > now}
            count, expires = self._windows.get(key, (0, now + window))
            if expires <= now:
                count, expires = 0, now + window
            self._windows[key] = (count + 1, expires)
            return count + 1

    def clear(self) -> None:
        with self._lock:
            self._windows.clear()


class RedisCounter:
    def __init__(self, url: str) -> None:
        self._redis = redis.Redis.from_url(url)

    def hit(self, key: str, window: int) -> int:
        pipe = self._redis.pipeline()
        pipe.incr(key)
        pipe.expire(key, window, nx=True)
        return pipe.execute()[0]

    def clear(self) -> None:
        for key in self._redis.scan_iter("rl:*"):
            self._redis.delete(key)


@lru_cache
def counter() -> MemoryCounter | RedisCounter:
    url = get_settings().redis_url
    return RedisCounter(url) if url else MemoryCounter()


def check(bucket: str, identity: str, limit: int, window: int) -> None:
    if not get_settings().rate_limit_enabled:
        return
    if counter().hit(f"rl:{bucket}:{identity}", window) > limit:
        raise TooManyRequests("Too many attempts. Please wait and try again.")


def rate_limit(bucket: str, limit: int, window: int = 60):
    """Per client IP. Behind a proxy run uvicorn with --proxy-headers and a trusted forwarded-allow-ips."""

    def dependency(request: Request) -> None:
        check(bucket, request.client.host if request.client else "unknown", limit, window)

    return Depends(dependency)
