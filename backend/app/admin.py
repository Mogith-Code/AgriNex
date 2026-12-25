"""Admin panel: farmers, officers, payments, crop rules, broadcasts and the audit log (A03–A13)."""
import threading
from dataclasses import replace
from datetime import datetime, timedelta, timezone
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field, model_validator

from .auth import admin
from .people import now
from .rules import Rule
from .schemas import In

SRI_LANKA = timezone(timedelta(hours=5, minutes=30))
LEGUMES = ("fabaceae", "legume", "leguminosae")


class AdminFarmer(BaseModel):
    uid: str
    name: str
    phone: str
    district: str
    landAcres: float
    lastCrop: str
    plan: str
    renewsAt: datetime | None
    deviceId: str | None
    fieldName: str
    joinedAt: datetime
    suspended: bool
    sample: bool


class AdminOfficer(BaseModel):
    uid: str
    name: str
    phone: str
    district: str
    areas: str
    qualification: str
    visitFee: int
    status: Literal["pending", "active", "rejected"]
    reason: str
    rating: float | None
    reviews: int
    visits: int
    earnings: int = Field(description="Visit fees of this month, LKR")
    appliedAt: datetime
    hasCertificate: bool
    sample: bool


class AdminPayment(BaseModel):
    id: str
    uid: str
    farmer: str
    plan: str
    amount: int
    status: str
    payhereRef: str | None
    at: datetime


class Reject(In):
    reason: str = Field(min_length=1, max_length=500)


class RuleEdit(In):
    crop: str = Field(min_length=1, max_length=40)
    family: str = Field(min_length=1, max_length=40)
    moisture: tuple[float, float]
    ph: tuple[float, float]
    avoidAfter: list[str] = Field(max_length=20)
    note: str = Field("", max_length=300)
    fertilizerText: str = Field("", max_length=1000)
    treatmentText: str = Field("", max_length=1000)

    @model_validator(mode="after")
    def ranges(self):
        for name, (low, high), least, most in (("Moisture", self.moisture, 0, 100), ("pH", self.ph, 3, 10)):
            if not least <= low < high <= most:
                raise ValueError(f"{name} must be {least}–{most} and the minimum must be below the maximum")
        self.crop, self.family = self.crop.strip(), self.family.strip()
        if not self.crop or not self.family:
            raise ValueError("The crop needs a name and a family")
        return self


class CropRule(BaseModel):
    crop: str
    family: str
    moisture: tuple[float, float]
    ph: tuple[float, float]
    avoidAfter: list[str]
    note: str
    fertilizerText: str
    treatmentText: str
    source: str


class NewBroadcast(In):
    title: str = Field(min_length=1, max_length=80)
    message: str = Field(min_length=1, max_length=500)
    type: Literal["Weather", "Disease", "Service", "General"]
    target: Literal["all", "district", "plan"]
    value: str = Field("", max_length=40, description="The district or plan. Empty for all.")


class Broadcast(NewBroadcast):
    id: str
    sentAt: datetime
    reached: int
    opened: int


class AuditRow(BaseModel):
    at: datetime
    admin: str
    action: str
    area: str
    details: str
    ip: str


class Audit:
    """Only grows. In memory for development; Firestore `auditLog` comes with the Firebase project."""
    KEEP = 1000

    def __init__(self, names: dict[str, str]):
        self.names, self.rows = names, []

    def write(self, request: Request, user: dict, action: str, area: str, details: str):
        ip = request.client.host if request.client else ""
        self.rows = [{"at": now(), "admin": self.names.get(user["uid"], "Admin"), "action": action, "area": area, "details": details, "ip": ip}, *self.rows][:self.KEEP]


def routes(people, visits, accounts, rules: dict[str, Rule], notices, audit: Audit | None) -> APIRouter:
    api = APIRouter(prefix="/v1/admin", tags=["Admin"])
    sent: list[dict] = []
    lock = threading.RLock()

    def ready(user: dict = Depends(admin)) -> dict:
        if people is None:
            raise HTTPException(501, "The admin panel is not connected yet.")
        return user

    def farmer(f: dict) -> dict:
        a = accounts.account(f["uid"], now())
        return {**f, "plan": a["plan"], "renewsAt": a["renewsAt"]}

    def month_fees(uid: str) -> int:
        today = datetime.now(SRI_LANKA)
        done = {r["bookingId"] for r in visits.reports.values() if r["officerUid"] == uid and (d := r["sentAt"].astimezone(SRI_LANKA)).year == today.year and d.month == today.month}
        return sum(visits.bookings[id]["visitFee"] for id in done)

    def officer(o: dict) -> dict:
        return {**o, "earnings": month_fees(o["uid"]), "hasCertificate": bool(o.get("certificate"))}

    def find(store: dict, id: str, what: str) -> dict:
        if id not in store:
            raise HTTPException(404, f"This {what} was not found.")
        return store[id]

    @api.get("/farmers", response_model=list[AdminFarmer])
    def farmers(user: dict = Depends(ready)):
        return [farmer(f) for f in list(people.farmers.values())]

    @api.post("/farmers/{uid}/{change}", response_model=AdminFarmer)
    def suspend(uid: str, change: Literal["suspend", "activate"], request: Request, user: dict = Depends(ready)):
        """A suspended farmer cannot use the API. The device keeps watering by its own rules."""
        f = find(people.farmers, uid, "farmer")
        f["suspended"] = change == "suspend"
        audit.write(request, user, "Suspended farmer" if f["suspended"] else "Activated farmer", "Farmers", f["name"])
        return farmer(f)

    @api.get("/officers", response_model=list[AdminOfficer])
    def officers(user: dict = Depends(ready)):
        """Newest application first."""
        return [officer(o) for o in sorted(people.officers.values(), key=lambda o: o["appliedAt"], reverse=True)]

    @api.get("/officers/{uid}/certificate", response_class=Response, responses={200: {"content": {"image/jpeg": {}}}})
    def certificate(uid: str, user: dict = Depends(ready)):
        photo = find(people.officers, uid, "officer").get("certificate")
        if not photo:
            raise HTTPException(404, "There is no certificate.")
        return Response(photo, media_type="image/jpeg", headers={"Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff"})

    def decide(uid, request, user, jobs, status, reason=""):
        with people.lock:
            o = find(people.officers, uid, "officer")
            if o["status"] != "pending":
                raise HTTPException(409, "This application was already answered.")
            o |= {"status": status, "reason": reason}
        ok = status == "active"
        audit.write(request, user, "Approved officer" if ok else "Rejected officer", "Soil Officers", o["name"])
        notices.tell(jobs, uid, "booking", "You are now a soil officer" if ok else "Your application was not accepted", "Farmers can book you" if ok else reason, f"application-{uid}")
        return officer(o)

    @api.post("/officers/{uid}/approve", response_model=AdminOfficer)
    def approve(uid: str, request: Request, jobs: BackgroundTasks, user: dict = Depends(ready)):
        return decide(uid, request, user, jobs, "active")

    @api.post("/officers/{uid}/reject", response_model=AdminOfficer)
    def reject(uid: str, body: Reject, request: Request, jobs: BackgroundTasks, user: dict = Depends(ready)):
        return decide(uid, request, user, jobs, "rejected", body.reason)

    @api.get("/payments", response_model=list[AdminPayment])
    def payments(user: dict = Depends(ready)):
        """Newest first. Payments that were never finished are left out."""
        rows = [p for p in list(accounts.payments.values()) if p["status"] not in ("pending", "cancelled")]
        return [{"id": p["id"], "uid": p["uid"], "farmer": people.farmers.get(p["uid"], {}).get("name") or p["name"] or "Unknown farmer", "plan": p["plan"], "amount": p["amount"], "status": p["status"], "payhereRef": p.get("payhereRef"), "at": p.get("paidAt") or p["createdAt"]}
                for p in sorted(rows, key=lambda p: p["createdAt"], reverse=True)]

    @api.get("/crop-rules", response_model=list[CropRule])
    def crop_rules(user: dict = Depends(ready)):
        return list(rules.values())

    @api.post("/crop-rules", response_model=CropRule)
    def save_rule(body: RuleEdit, request: Request, user: dict = Depends(ready)):
        """Changes a crop, or adds a new one. The next crop advice already uses it."""
        new = body.model_dump() | {"moisture": list(body.moisture), "ph": list(body.ph), "avoidAfter": [c.strip() for c in body.avoidAfter if c.strip()]}
        with lock:
            key = next((k for k in rules if k.lower() == body.crop.lower()), None)
            if key:
                new["crop"] = key
                rules[key] = replace(rules[key], **new, legume=body.family.lower() in LEGUMES)
            else:
                # The form has no temperature, days or doses. Those checks are then left out, not guessed.
                rules[body.crop] = Rule(**new, legume=body.family.lower() in LEGUMES, temp=None, days=None, tips="", compostKgPerHa=None, fertilizerKgPerHa=[], source="AgriNex admin", toCheck=["temp", "days", "fertilizer"])
        audit.write(request, user, "Updated crop rule" if key else "Added crop rule", "Crop Rules", new["crop"])
        return rules[new["crop"]]

    def with_opened(b: dict) -> dict:
        opened = sum(1 for uid in b["uids"] for n in notices.items.get(uid, []) if n["id"] == f"alert-{b['id']}" and n["read"])
        return {**{k: v for k, v in b.items() if k != "uids"}, "reached": len(b["uids"]), "opened": opened}

    @api.post("/broadcast", response_model=Broadcast, status_code=201)
    def broadcast(body: NewBroadcast, request: Request, jobs: BackgroundTasks, user: dict = Depends(ready)):
        """Sends one message to all farmers, a district or a plan. Suspended farmers are left out."""
        everyone = [farmer(f) for f in list(people.farmers.values()) if not f["suspended"]]
        to = [f["uid"] for f in everyone if body.target == "all" or f[body.target] == body.value]
        if not to:
            raise HTTPException(409, "No farmer matches this target.")
        b = {**body.model_dump(), "id": uuid4().hex, "sentAt": now(), "uids": to}
        sent.insert(0, b)
        for uid in to:
            notices.tell(jobs, uid, "alert", body.title, body.message, f"alert-{b['id']}")
        audit.write(request, user, "Sent broadcast", "Alerts", body.title)
        return with_opened(b)

    @api.get("/alerts", response_model=list[Broadcast])
    def alerts(user: dict = Depends(ready)):
        """Newest first."""
        return [with_opened(b) for b in sent]

    @api.get("/audit", response_model=list[AuditRow])
    def log(user: dict = Depends(ready)):
        """Newest first."""
        return audit.rows

    return api
