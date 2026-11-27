"""Realtime fan-out. Channels: `user:<id>`, `order:<id>`.

`publish` is safe to call from sync request threads and Celery workers. With Redis configured every
process publishes to Redis and each API process relays to its own sockets.
"""

import asyncio
import json
import logging
from collections import defaultdict
from typing import Any

import redis
import redis.asyncio as aioredis
from fastapi import WebSocket
from fastapi.encoders import jsonable_encoder

from app.core.config import get_settings

log = logging.getLogger(__name__)
REDIS_TOPIC = "stitchlink:realtime"


class Hub:
    def __init__(self) -> None:
        self._channels: dict[str, set[WebSocket]] = defaultdict(set)
        self._loop: asyncio.AbstractEventLoop | None = None
        self._redis: redis.Redis | None = None

    def bind_loop(self, loop: asyncio.AbstractEventLoop) -> None:
        self._loop = loop

    def subscribe(self, channel: str, socket: WebSocket) -> None:
        self._channels[channel].add(socket)

    def unsubscribe(self, socket: WebSocket, channel: str | None = None) -> None:
        for name in [channel] if channel else list(self._channels):
            self._channels.get(name, set()).discard(socket)
            if name in self._channels and not self._channels[name]:
                del self._channels[name]

    async def _fan_out(self, channels: list[str], message: dict) -> None:
        sockets = set().union(*(self._channels.get(c, set()) for c in channels))
        for socket in sockets:
            try:
                await socket.send_json(message)
            except Exception:  # dead connection: drop it, the client reconnects
                self.unsubscribe(socket)

    def publish(self, channels: list[str], event: str, data: Any) -> None:
        message = {"event": event, "data": jsonable_encoder(data)}
        url = get_settings().redis_url
        if url:
            self._redis = self._redis or redis.Redis.from_url(url)
            self._redis.publish(REDIS_TOPIC, json.dumps({"channels": channels, "message": message}))
        elif self._loop and self._loop.is_running():
            asyncio.run_coroutine_threadsafe(self._fan_out(channels, message), self._loop)

    async def relay_from_redis(self) -> None:
        url = get_settings().redis_url
        if not url:
            return
        while True:
            try:
                async with aioredis.from_url(url) as client, client.pubsub() as pubsub:
                    await pubsub.subscribe(REDIS_TOPIC)
                    async for item in pubsub.listen():
                        if item["type"] == "message":
                            payload = json.loads(item["data"])
                            await self._fan_out(payload["channels"], payload["message"])
            except asyncio.CancelledError:
                raise
            except Exception:
                log.exception("realtime relay lost Redis, retrying")
                await asyncio.sleep(2)


hub = Hub()
