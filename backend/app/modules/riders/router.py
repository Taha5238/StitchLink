from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_rider
from app.core.http import Data, Message
from app.core.ratelimit import rate_limit
from app.modules.analytics.performance import rider_performance
from app.modules.riders import schemas as s
from app.modules.riders import service
from app.modules.riders.models import Rider
from app.modules.tailors import verification
from app.modules.tailors.models import DocumentType
from app.modules.tailors.schemas import DocumentIn, DocumentOut

router = APIRouter(prefix="/riders", tags=["Riders"])


@router.get("/me", response_model=Data[s.RiderOut])
def me(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    return {"data": service.rider_out(db, rider)}


@router.patch("/me", response_model=Data[s.RiderOut])
def update_me(body: s.RiderDetailsIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.save_details(db, rider, body)
    return {"data": service.rider_out(db, rider)}


@router.put("/me/vehicle", response_model=Data[s.RiderOut])
def vehicle(body: s.VehicleIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.save_vehicle(db, rider, body)
    return {"data": service.rider_out(db, rider)}


@router.put("/me/documents/{doc_type}", response_model=Data[DocumentOut])
def put_document(
    doc_type: DocumentType,
    body: DocumentIn,
    rider: Rider = Depends(current_rider),
    db: Session = Depends(get_db),
):
    return {"data": verification.put_document(db, rider.user, doc_type, body.file_id, body.expiry_date)}


@router.post("/me/submit", response_model=Data[s.RiderOut])
def submit(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    verification.mark_submitted(db, rider, service.missing_registration(rider))
    return {"data": service.rider_out(db, rider)}


@router.get("/me/availability", response_model=Data[s.Availability])
def availability(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    return {"data": service.today_summary(db, rider)}


@router.put("/me/online", response_model=Data[s.Availability])
def online(body: s.OnlineIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.set_online(db, rider, body.online)
    return {"data": service.today_summary(db, rider)}


@router.put("/me/schedule", response_model=Data[s.RiderOut])
def schedule(body: s.ScheduleIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.save_schedule(db, rider, body)
    return {"data": service.rider_out(db, rider)}


@router.put("/me/break", response_model=Data[s.RiderOut])
def break_time(body: s.BreakIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.save_break(db, rider, body)
    return {"data": service.rider_out(db, rider)}


@router.post("/me/location", response_model=Data[Message], dependencies=[rate_limit("location", 120)])
def location(body: s.LocationIn, rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    service.record_location(db, rider, body)
    return {"data": {"message": "Location updated."}}


@router.get("/me/performance", response_model=Data[s.Performance])
def performance(rider: Rider = Depends(current_rider), db: Session = Depends(get_db)):
    return {"data": rider_performance(db, rider)}
