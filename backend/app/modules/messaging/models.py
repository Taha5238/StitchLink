import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import ForeignKey, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Entity, str_enum
from app.modules.users.models import User


class MessageType(StrEnum):
    TEXT = "text"
    IMAGE = "image"
    FILE = "file"
    LOCATION = "location"
    MEASUREMENT = "measurement"
    DESIGN = "design"


class Conversation(Entity):
    __tablename__ = "conversations"

    # Deterministic key ("order:<id>:<userA>:<userB>") prevents duplicate threads.
    key: Mapped[str] = mapped_column(String(160), unique=True)
    order_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    last_message_at: Mapped[datetime | None]
    participants: Mapped[list["ConversationParticipant"]] = relationship(
        cascade="all, delete-orphan", lazy="selectin"
    )


class ConversationParticipant(Entity):
    __tablename__ = "conversation_participants"
    __table_args__ = (UniqueConstraint("conversation_id", "user_id"),)

    conversation_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("conversations.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    last_read_at: Mapped[datetime | None]
    user: Mapped[User] = relationship(lazy="joined")


class ChatMessage(Entity):
    __tablename__ = "messages"

    conversation_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("conversations.id", ondelete="CASCADE"), index=True
    )
    sender_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"))
    type: Mapped[MessageType] = mapped_column(str_enum(MessageType), default=MessageType.TEXT)
    body: Mapped[str] = mapped_column(String(2000), default="")
    file_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("files.id", ondelete="SET NULL"), index=True)
    meta: Mapped[dict | None] = mapped_column(JSONB)  # location coordinates, referenced ids
