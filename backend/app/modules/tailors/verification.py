"""Registration review shared by tailors and riders."""

import uuid
from datetime import date

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Conflict, Invalid
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.notifications.service import notify, notify_admins
from app.modules.platform import audit
from app.modules.riders.models import Rider
from app.modules.tailors.models import (
    DocumentStatus,
    DocumentType,
    Tailor,
    VerificationDocument,
    VerificationStatus,
)
from app.modules.users.models import AccountType, User

D = DocumentType
ALLOWED = {
    AccountType.TAILOR: (D.CNIC_FRONT, D.CNIC_BACK, D.BUSINESS_PROOF, D.SHOP_PHOTO, D.TAX, D.BANK_PROOF),
    AccountType.RIDER: (
        D.CNIC_FRONT,
        D.CNIC_BACK,
        D.SELFIE,
        D.VEHICLE_REGISTRATION,
        D.VEHICLE_PHOTO,
        D.DRIVING_LICENSE,
        D.INSURANCE,
    ),
}
REQUIRED = {
    AccountType.TAILOR: (D.CNIC_FRONT, D.CNIC_BACK),
    AccountType.RIDER: (D.CNIC_FRONT, D.CNIC_BACK, D.VEHICLE_REGISTRATION),
}


def documents(db: Session, user_id: uuid.UUID) -> list[VerificationDocument]:
    stmt = select(VerificationDocument).where(VerificationDocument.user_id == user_id)
    return list(db.scalars(stmt.order_by(VerificationDocument.doc_type)))


def put_document(
    db: Session, user: User, doc_type: DocumentType, file_id: uuid.UUID, expiry: date | None
) -> VerificationDocument:
    if doc_type not in ALLOWED[user.account_type]:
        raise Invalid("This document type is not needed for your account.")
    if expiry and expiry <= date.today():
        raise Invalid("This document has expired.")
    claim_file(db, file_id, user, FilePurpose.DOCUMENT)
    row = db.scalar(
        select(VerificationDocument).where(
            VerificationDocument.user_id == user.id, VerificationDocument.doc_type == doc_type
        )
    ) or VerificationDocument(user_id=user.id, doc_type=doc_type)
    row.file_id, row.expiry_date = file_id, expiry
    row.status, row.review_note, row.reviewed_by, row.reviewed_at = DocumentStatus.PENDING, None, None, None
    db.add(row)
    db.commit()
    return row


def missing_documents(db: Session, user: User) -> list[str]:
    present = {d.doc_type for d in documents(db, user.id) if d.status != DocumentStatus.REJECTED}
    return [f"{d.value} document" for d in REQUIRED[user.account_type] if d not in present]


def mark_submitted(db: Session, profile: Tailor | Rider, missing: list[str]) -> None:
    if profile.verification_status in (VerificationStatus.SUBMITTED, VerificationStatus.APPROVED):
        raise Conflict("Your registration is already submitted.")
    missing = missing + missing_documents(db, profile.user)
    if missing:
        raise Invalid("Complete your registration first.", code="incomplete_registration", details=missing)
    profile.verification_status = VerificationStatus.SUBMITTED
    profile.submitted_at, profile.rejection_reason = utcnow(), None
    kind = profile.user.account_type.value
    notify_admins(
        db,
        f"{kind}s:write",
        f"New {kind} registration",
        f"{profile.user.full_name} ({profile.code}) is waiting for verification.",
    )
    db.commit()


def review(db: Session, actor: User, profile: Tailor | Rider, approve: bool, reason: str | None) -> None:
    kind = profile.user.account_type.value
    if profile.verification_status != VerificationStatus.SUBMITTED:
        raise Conflict("This application is not waiting for review.")
    if not approve and not reason:
        raise Invalid("Give a reason for the rejection.")
    if approve:
        if missing := missing_documents(db, profile.user):
            raise Conflict("Required documents are missing or rejected.", details=missing)
    now = utcnow()
    profile.verification_status = VerificationStatus.APPROVED if approve else VerificationStatus.REJECTED
    profile.reviewed_at, profile.reviewed_by = now, actor.id
    profile.rejection_reason = None if approve else reason
    if approve:
        for doc in documents(db, profile.user_id):
            if doc.status == DocumentStatus.PENDING:
                doc.status, doc.reviewed_by, doc.reviewed_at = DocumentStatus.VERIFIED, actor.id, now
    note = "Your account is verified. You can start receiving work." if approve else f"Not approved: {reason}"
    notify(db, profile.user_id, "verification.updated", status=profile.verification_status.value, note=note)
    audit.record(
        db,
        actor,
        "approve" if approve else "reject",
        f"{kind}s",
        f"{profile.user.full_name} ({profile.code}) {profile.verification_status.value}",
        profile,
        {"reason": reason},
    )
    db.commit()


def review_document(db: Session, actor: User, doc: VerificationDocument, verified: bool, note: str | None):
    if not verified and not note:
        raise Invalid("Explain what is wrong with this document.")
    doc.status = DocumentStatus.VERIFIED if verified else DocumentStatus.REJECTED
    doc.review_note, doc.reviewed_by, doc.reviewed_at = note, actor.id, utcnow()
    owner = db.get(User, doc.user_id)
    if not verified:
        notify(
            db,
            owner.id,
            "verification.updated",
            status="needs attention",
            note=f"Please upload your {doc.doc_type.value.replace('_', ' ')} again: {note}",
        )
    audit.record(
        db,
        actor,
        "approve" if verified else "reject",
        f"{owner.account_type.value}s",
        f"{doc.doc_type.value} for {owner.full_name}",
        doc,
    )
    db.commit()
