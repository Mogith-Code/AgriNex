"""Soil test bookings and reports (F42–F45, O04–O10). Kept in `bookings` and `soilReports`."""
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
    def __init__(self, db):
        self.db = db

    def taken(self, officer: str, tx=None) -> list[str]:
        return sorted(slot(b) for b in (tx or self.db).find("bookings", officerUid=officer) if b["status"] in OPEN)

    def report_for(self, id: str, uid: str):
        r = self.db.get("soilReports", id)
        return r if r and r["farmerUid"] == uid else None


def slot(b) -> str:
    return f"{b['day']} {b['time']}"


def hide_phone(phone: str) -> str:
    d = "".join(c for c in phone if c.isdigit())[-9:]
    return f"+94 {d[:2]} ••• {d[-4:]}" if len(d) == 9 else ""


def routes(store: Bookings, people: People, notices) -> APIRouter:
    api = APIRouter(tags=["Soil tests"])
    db = store.db

    def officer(user: dict = Depends(signed_in)) -> dict:
        """The approved record decides, not a word in the request."""
        o = people.officer(user["uid"])
        if o is None or o["status"] != "active":
            raise HTTPException(403, "Only an approved soil officer can do this.")
        return o

    def when(b):
        d = date.fromisoformat(b["day"])
        return f"{d:%a} {d.day} {d:%b}, {b['time']}"

    def for_officer(b):
        # The phone number opens after the officer accepts.
        return b if b["status"] in ("accepted", "done") else {**b, "farmerPhone": hide_phone(b["farmerPhone"])}

    def booking_of(tx, id: str, key: str, uid: str) -> dict:
        b = tx.get("bookings", id)
        if b is None or b[key] != uid:
            raise HTTPException(404, "This booking was not found.")
        return b

    @api.post("/v1/bookings", response_model=Booking, status_code=201)
    def book(body: NewBooking, jobs: BackgroundTasks, user: dict = Depends(signed_in)):
        """No payment is taken here. The design has no checkout for bookings."""
        away = (body.day - datetime.now(SRI_LANKA).date()).days

        def work(tx):
            farmer, o = tx.get("users", user["uid"]), tx.get("officers", body.officerUid)
            if not farmer or not farmer.get("name"):
                raise HTTPException(409, "Please fill in your profile first.")
            if o is None or o["status"] != "active":
                raise HTTPException(404, "This officer is not available.")
            if o["uid"] == user["uid"]:
                raise HTTPException(409, "You cannot book yourself.")
            if not FIRST_DAY <= away <= LAST_DAY:
                raise HTTPException(422, "Please choose another day.")
            b = {**body.model_dump(), "day": body.day.isoformat(), "id": uuid4().hex, "status": "requested", "farmerUid": user["uid"], "farmerName": farmer["name"], "farmerPhone": farmer["phone"], "district": farmer["district"],
                 "lastCrop": farmer["lastCrop"], "officerName": o["name"], "visitFee": o["visitFee"], "bookingFee": BOOKING_FEE, "createdAt": now()}
            open_ones = [x for x in tx.find("bookings", officerUid=o["uid"]) if x["status"] in OPEN]
            if any(slot(x) == slot(b) for x in open_ones):
                raise HTTPException(409, "This time was just booked. Please choose another one.")
            if any(x["farmerUid"] == user["uid"] and x["fieldName"] == body.fieldName for x in open_ones):
                raise HTTPException(409, "You already have a visit with this officer for this field.")
            tx.put("bookings", b["id"], b)
            return b
        b = db.run(work)
        notices.tell(jobs, b["officerUid"], "booking", f"New request: {b['farmerName']}", f"{b['district']} · {body.fieldAcres:g} acres · {when(b)}", f"booking-{b['id']}")
        return b

    @api.get("/v1/bookings", response_model=list[Booking])
    def mine(user: dict = Depends(signed_in)):
        """Newest first."""
        return db.find("bookings", newest="createdAt", farmerUid=user["uid"])

    @api.post("/v1/bookings/{id}/cancel", response_model=Booking)
    def cancel(id: str, jobs: BackgroundTasks, user: dict = Depends(signed_in)):
        def work(tx):
            b = booking_of(tx, id, "farmerUid", user["uid"])
            if b["status"] not in OPEN:
                raise HTTPException(409, "This visit cannot be cancelled any more.")
            tx.patch("bookings", id, {"status": "cancelled"})
            return b | {"status": "cancelled"}
        b = db.run(work)
        notices.tell(jobs, b["officerUid"], "booking", f"Visit cancelled: {b['farmerName']}", when(b), f"cancelled-{id}")
        return b

    @api.get("/v1/reports", response_model=list[Report])
    def my_reports(user: dict = Depends(signed_in)):
        """Newest first."""
        return db.find("soilReports", newest="sentAt", farmerUid=user["uid"])

    @api.get("/v1/officer/bookings", response_model=list[Booking])
    def requests(o: dict = Depends(officer)):
        """All requests and visits, the next visit first."""
        return [for_officer(b) for b in sorted(db.find("bookings", officerUid=o["uid"]), key=lambda b: (b["day"], TIMES.index(b["time"])))]

    @api.post("/v1/officer/bookings/{id}/report", response_model=Report, status_code=201)
    def send_report(id: str, body: NewReport, jobs: BackgroundTasks, o: dict = Depends(officer)):
        """Finishes the visit and gives the farmer the soil values. Must stay above the accept/decline route, which also matches this path."""
        def work(tx):
            b, fresh = booking_of(tx, id, "officerUid", o["uid"]), tx.get("officers", o["uid"])
            if b["status"] != "accepted":
                raise HTTPException(409, "Accept the request before you send a report." if b["status"] == "requested" else "This visit is already closed.")
            r = {**body.model_dump(), "id": uuid4().hex, "bookingId": id, "source": "officer", "farmerUid": b["farmerUid"], "officerUid": o["uid"], "officerName": o["name"], "farmerName": b["farmerName"],
                 "fieldName": b["fieldName"], "fieldAcres": b["fieldAcres"], "visitFee": b["visitFee"], "sentAt": now()}
            tx.patch("bookings", id, {"status": "done"})
            tx.patch("officers", o["uid"], {"visits": fresh["visits"] + 1})
            tx.put("soilReports", r["id"], r)
            return r
        r = db.run(work)
        notices.tell(jobs, r["farmerUid"], "report", "Your soil report is ready", o["name"], f"report-{r['id']}")
        return r

    @api.post("/v1/officer/bookings/{id}/{decision}", response_model=Booking)
    def decide(id: str, decision: Literal["accept", "decline"], jobs: BackgroundTasks, o: dict = Depends(officer)):
        status = "accepted" if decision == "accept" else "declined"

        def work(tx):
            b = booking_of(tx, id, "officerUid", o["uid"])
            if b["status"] != "requested":
                raise HTTPException(409, "This request was already answered or cancelled.")
            tx.patch("bookings", id, {"status": status})
            return b | {"status": status}
        b = db.run(work)
        title = f"{o['name']} accepted your visit" if decision == "accept" else f"{o['name']} cannot visit"
        notices.tell(jobs, b["farmerUid"], "booking", title, when(b) if decision == "accept" else "Please choose another officer or day", f"answer-{id}")
        return for_officer(b)

    @api.get("/v1/officer/reports", response_model=list[Report])
    def sent(o: dict = Depends(officer)):
        """Newest first."""
        return db.find("soilReports", newest="sentAt", officerUid=o["uid"])

    return api
