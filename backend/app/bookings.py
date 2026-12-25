"""Soil test bookings and reports (F42–F45, O04–O10)."""
import threading
from datetime import date, datetime, timedelta, timezone
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from pydantic import BaseModel, Field

from .auth import signed_in
from .people import People, now
from .schemas import In

BOOKING_FEE = 100  # LKR, for AgriNex. The officer keeps the visit fee.
TIMES = ("9:00 AM", "11:00 AM", "2:00 PM")
FIRST_DAY, LAST_DAY = 2, 30  # days from today
SRI_LANKA = timezone(timedelta(hours=5, minutes=30))
OPEN = ("requested", "accepted")


class NewBooking(In):
    officerUid: str = Field(max_length=128)
    day: date
    time: Literal[TIMES]
    fieldName: str = Field(min_length=1, max_length=60)
    fieldAcres: float = Field(gt=0, le=1000)
    notes: str = Field("", max_length=500)


class NewReport(In):
    N: float = Field(ge=0, le=1000)
    P: float = Field(ge=0, le=1000)
    K: float = Field(ge=0, le=2000)
    pH: float = Field(ge=3, le=10)
    EC: float = Field(ge=0, le=20)
    testDate: str = Field(min_length=1, max_length=30)
    lab: str = Field("Soil officer", max_length=60)
    notes: str = Field("", max_length=1000)


class Booking(BaseModel):
    id: str
    status: Literal["requested", "accepted", "declined", "cancelled", "done"]
    officerUid: str
    officerName: str
    farmerName: str
    farmerPhone: str
    district: str
    lastCrop: str
    day: date
    time: str
    fieldName: str
    fieldAcres: float
    notes: str
    visitFee: int
    bookingFee: int
    createdAt: datetime


class Report(BaseModel):
    N: float
    P: float
    K: float
    pH: float
    EC: float
    testDate: str
    lab: str
    notes: str
    id: str
    bookingId: str
    officerName: str
    farmerName: str
    fieldName: str
    fieldAcres: float
    sentAt: datetime


class Bookings:
    def __init__(self):
        self.bookings: dict[str, dict] = {}
        self.reports: dict[str, dict] = {}
        self.lock = threading.RLock()

    def taken(self, officer: str) -> list[str]:
        return sorted(f"{b['day'].isoformat()} {b['time']}" for b in self.bookings.values() if b["officerUid"] == officer and b["status"] in OPEN)

    def report_for(self, id: str, uid: str):
        r = self.reports.get(id)
        return r if r and r["farmerUid"] == uid else None


def hide_phone(phone: str) -> str:
    d = "".join(c for c in phone if c.isdigit())[-9:]
    return f"+94 {d[:2]} ••• {d[-4:]}" if len(d) == 9 else ""


def routes(store: Bookings | None, people: People | None, notices=None) -> APIRouter:
    api = APIRouter(tags=["Soil tests"])

    def ready():
        if store is None:
            raise HTTPException(501, "Bookings are not connected yet.")
        return store

    def officer(user: dict = Depends(signed_in)) -> dict:
        """The approved record decides, not a word in the request."""
        ready()
        o = people.officers.get(user["uid"])
        if o is None or o["status"] != "active":
            raise HTTPException(403, "Only an approved soil officer can do this.")
        return o

    def tell(jobs, uid, title, detail, id, type="booking"):
        if notices:
            notices.tell(jobs, uid, type, title, detail, id)

    def when(b):
        return f"{b['day']:%a} {b['day'].day} {b['day']:%b}, {b['time']}"

    def for_officer(b):
        # The phone number opens after the officer accepts.
        return b if b["status"] in ("accepted", "done") else {**b, "farmerPhone": hide_phone(b["farmerPhone"])}

    def booking_of(id: str, key: str, uid: str) -> dict:
        b = ready().bookings.get(id)
        if b is None or b[key] != uid:
            raise HTTPException(404, "This booking was not found.")
        return b

    @api.post("/v1/bookings", response_model=Booking, status_code=201)
    def book(body: NewBooking, jobs: BackgroundTasks, user: dict = Depends(signed_in)):
        """No payment is taken here. The design has no checkout for bookings."""
        db = ready()
        farmer = people.farmers.get(user["uid"])
        if farmer is None:
            raise HTTPException(409, "Please fill in your profile first.")
        o = people.officers.get(body.officerUid)
        if o is None or o["status"] != "active":
            raise HTTPException(404, "This officer is not available.")
        if o["uid"] == user["uid"]:
            raise HTTPException(409, "You cannot book yourself.")
        away = (body.day - datetime.now(SRI_LANKA).date()).days
        if not FIRST_DAY <= away <= LAST_DAY:
            raise HTTPException(422, "Please choose another day.")
        with db.lock:
            if f"{body.day.isoformat()} {body.time}" in db.taken(o["uid"]):
                raise HTTPException(409, "This time was just booked. Please choose another one.")
            if any(b["farmerUid"] == user["uid"] and b["officerUid"] == o["uid"] and b["fieldName"] == body.fieldName and b["status"] in OPEN for b in db.bookings.values()):
                raise HTTPException(409, "You already have a visit with this officer for this field.")
            b = {**body.model_dump(), "id": uuid4().hex, "status": "requested", "farmerUid": user["uid"], "farmerName": farmer["name"], "farmerPhone": farmer["phone"], "district": farmer["district"],
                 "lastCrop": farmer["lastCrop"], "officerName": o["name"], "visitFee": o["visitFee"], "bookingFee": BOOKING_FEE, "createdAt": now()}
            db.bookings[b["id"]] = b
        tell(jobs, o["uid"], f"New request: {farmer['name']}", f"{farmer['district']} · {body.fieldAcres:g} acres · {when(b)}", f"booking-{b['id']}")
        return b

    @api.get("/v1/bookings", response_model=list[Booking])
    def mine(user: dict = Depends(signed_in)):
        """Newest first."""
        return sorted((b for b in ready().bookings.values() if b["farmerUid"] == user["uid"]), key=lambda b: b["createdAt"], reverse=True)

    @api.post("/v1/bookings/{id}/cancel", response_model=Booking)
    def cancel(id: str, jobs: BackgroundTasks, user: dict = Depends(signed_in)):
        b = booking_of(id, "farmerUid", user["uid"])
        with store.lock:
            if b["status"] not in OPEN:
                raise HTTPException(409, "This visit cannot be cancelled any more.")
            b["status"] = "cancelled"
        tell(jobs, b["officerUid"], f"Visit cancelled: {b['farmerName']}", when(b), f"cancelled-{id}")
        return b

    @api.get("/v1/reports", response_model=list[Report])
    def my_reports(user: dict = Depends(signed_in)):
        """Newest first."""
        return sorted((r for r in ready().reports.values() if r["farmerUid"] == user["uid"]), key=lambda r: r["sentAt"], reverse=True)

    @api.get("/v1/officer/bookings", response_model=list[Booking])
    def requests(o: dict = Depends(officer)):
        """All requests and visits, the next visit first."""
        return [for_officer(b) for b in sorted(store.bookings.values(), key=lambda b: (b["day"], TIMES.index(b["time"]))) if b["officerUid"] == o["uid"]]

    @api.post("/v1/officer/bookings/{id}/report", response_model=Report, status_code=201)
    def send_report(id: str, body: NewReport, jobs: BackgroundTasks, o: dict = Depends(officer)):
        """Finishes the visit and gives the farmer the soil values. Must stay above the accept/decline route, which also matches this path."""
        b = booking_of(id, "officerUid", o["uid"])
        with store.lock:
            if b["status"] != "accepted":
                raise HTTPException(409, "Accept the request before you send a report." if b["status"] == "requested" else "This visit is already closed.")
            b["status"] = "done"
            o["visits"] += 1
            r = {**body.model_dump(), "id": uuid4().hex, "bookingId": id, "farmerUid": b["farmerUid"], "officerUid": o["uid"], "officerName": o["name"], "farmerName": b["farmerName"], "fieldName": b["fieldName"], "fieldAcres": b["fieldAcres"], "sentAt": now()}
            store.reports[r["id"]] = r
        tell(jobs, b["farmerUid"], "Your soil report is ready", o["name"], f"report-{r['id']}", "report")
        return r

    @api.post("/v1/officer/bookings/{id}/{decision}", response_model=Booking)
    def decide(id: str, decision: Literal["accept", "decline"], jobs: BackgroundTasks, o: dict = Depends(officer)):
        b = booking_of(id, "officerUid", o["uid"])
        with store.lock:
            if b["status"] != "requested":
                raise HTTPException(409, "This request was already answered or cancelled.")
            b["status"] = "accepted" if decision == "accept" else "declined"
        title = f"{o['name']} accepted your visit" if decision == "accept" else f"{o['name']} cannot visit"
        tell(jobs, b["farmerUid"], title, when(b) if decision == "accept" else "Please choose another officer or day", f"answer-{id}")
        return for_officer(b)

    @api.get("/v1/officer/reports", response_model=list[Report])
    def sent(o: dict = Depends(officer)):
        """Newest first."""
        return sorted((r for r in store.reports.values() if r["officerUid"] == o["uid"]), key=lambda r: r["sentAt"], reverse=True)

    return api
