"""`/api/v1/ws` — realtime channel.

The client authenticates with its first frame (tokens in URLs end up in logs):
    {"type": "auth", "token": "<access token>"}
Then: {"type": "subscribe", "order_id": ...}, {"type": "unsubscribe", "order_id": ...},
{"type": "location", "latitude": ..., "longitude": ...} (riders), {"type": "typing", "conversation_id": ...},
{"type": "ping"}.
"""

import asyncio
import uuid

from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from pydantic import ValidationError
from starlette.concurrency import run_in_threadpool

from app.core import database
from app.core.dependencies import authenticate_token
from app.core.errors import AppError
from app.core.ratelimit import MemoryCounter
from app.modules.files.service import _order_participant
from app.modules.messaging import service as messaging
from app.modules.riders import service as riders
from app.modules.riders.models import Rider
from app.modules.riders.schemas import LocationIn
from app.modules.users.models import AccountType
from app.websocket.hub import hub

router = APIRouter()
AUTH_SECONDS = 10
REVALIDATE_SECONDS = 60
MAX_MESSAGES_PER_MINUTE = 120


def _with_session(token: str, work):
    """Every frame re-checks the session, so logout and suspension cut the socket off."""
    database.get_engine()
    with database.SessionLocal() as db:
        return work(db, authenticate_token(db, token).user)


async def _call(token: str, work):
    return await run_in_threadpool(_with_session, token, work)


def _can_watch(order_id: uuid.UUID):
    def work(db, user):
        if user.account_type == AccountType.ADMIN:
            return bool(user.permission_codes & {"orders:read", "operations:read"})
        return _order_participant(db, user, order_id)

    return work


def _record_location(frame: dict):
    def work(db, user):
        if user.account_type != AccountType.RIDER:
            return
        data = LocationIn(**{k: frame.get(k) for k in ("latitude", "longitude", "accuracy_m")})
        riders.record_location(db, db.query(Rider).filter_by(user_id=user.id).one(), data)

    return work


def _typing(conversation_id: uuid.UUID):
    def work(db, user):
        conversation, _ = messaging.membership(db, user, conversation_id)
        return user.id, [p.user_id for p in conversation.participants if p.user_id != user.id]

    return work


@router.websocket("/ws")
async def realtime(socket: WebSocket) -> None:
    await socket.accept()
    token = ""
    try:
        first = await asyncio.wait_for(socket.receive_json(), AUTH_SECONDS)
        if first.get("type") != "auth":
            raise ValueError("first frame must authenticate")
        token = str(first.get("token", ""))
        user_id = await _call(token, lambda db, user: user.id)
    except WebSocketDisconnect:
        return
    except (AppError, ValueError, KeyError, AttributeError, TimeoutError):
        await socket.close(code=4401)
        return
    hub.subscribe(f"user:{user_id}", socket)
    await socket.send_json({"event": "ready", "data": {"user_id": str(user_id)}})
    counter = MemoryCounter()
    try:
        while True:
            try:
                frame = await asyncio.wait_for(socket.receive_json(), REVALIDATE_SECONDS)
            except TimeoutError:
                await _call(token, lambda db, user: None)  # drop idle sockets of ended sessions
                continue
            if counter.hit("ws", 60) > MAX_MESSAGES_PER_MINUTE:
                await socket.close(code=4429)
                break
            try:
                await _handle(socket, token, frame)
            except AppError as exc:
                if exc.status == 401:
                    raise
                await socket.send_json({"event": "error", "data": {"code": exc.code, "message": exc.message}})
            except (ValueError, KeyError, AttributeError, TypeError, ValidationError):
                await socket.send_json(
                    {"event": "error", "data": {"code": "bad_frame", "message": "Invalid frame."}}
                )
    except WebSocketDisconnect:
        pass
    except AppError:
        await socket.close(code=4401)
    finally:
        hub.unsubscribe(socket)


async def _handle(socket: WebSocket, token: str, frame: dict) -> None:
    kind = frame.get("type")
    if kind == "ping":
        await socket.send_json({"event": "pong", "data": None})
    elif kind == "auth":
        await _call(str(frame.get("token", "")), lambda db, user: None)
    elif kind in ("subscribe", "unsubscribe"):
        order_id = uuid.UUID(str(frame["order_id"]))
        if kind == "unsubscribe":
            hub.unsubscribe(socket, f"order:{order_id}")
        elif await _call(token, _can_watch(order_id)):
            hub.subscribe(f"order:{order_id}", socket)
        else:
            await socket.send_json({"event": "error", "data": {"code": "forbidden", "message": "Not allowed."}})
            return
        await socket.send_json({"event": f"{kind}d", "data": {"order_id": str(order_id)}})
    elif kind == "location":
        await _call(token, _record_location(frame))
    elif kind == "typing":
        conversation_id = uuid.UUID(str(frame["conversation_id"]))
        sender, others = await _call(token, _typing(conversation_id))
        hub.publish(
            [f"user:{u}" for u in others], "chat.typing", {"conversation_id": conversation_id, "user_id": sender}
        )
    else:
        raise ValueError("unknown frame")
