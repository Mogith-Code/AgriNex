"""Admin panel: farmers, officers, payments, crop rules, broadcasts and the audit log (A03–A13)."""
from dataclasses import replace
from datetime import datetime, timedelta, timezone
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field, model_validator

from .auth import admin
from .payments import plan_of
from .people import certificate_path, now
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
    crop: str = Field(min_length=1, max_length=40, pattern=r"^[^/]+$")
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
    """Kept in `auditLog`. Entries are only added."""
    SHOW = 1000

    def __init__(self, db, proxy: bool = False):
        self.db, self.proxy = db, proxy

    def write(self, request: Request, user: dict, action: str, area: str, details: str):
        ip = request.client.host if request.client else ""
        if self.proxy:
            # Cloud Run adds the caller's real address at the end. The part before it can be made up.
            ip = request.headers.get("x-forwarded-for", ip).split(",")[-1].strip()
        name = user.get("name") or (self.db.get("admins", user["uid"]) or {}).get("name") or "Admin"
        self.db.put("auditLog", uuid4().hex, {"at": now(), "adminUid": user["uid"], "admin": name, "action": action, "area": area, "details": details, "ip": ip})


def routes(people, accounts, rules, notices, audit: Audit) -> APIRouter:
    api = APIRouter(prefix="/v1/admin", tags=["Admin"])
    db = people.db

    def farmer(f: dict) -> dict:
        a = plan_of(f, now())
        return {**f, "plan": a["plan"], "renewsAt": a["renewsAt"]}

    def officer(o: dict) -> dict:
        """With the visit fees of this month."""
        today, fees = datetime.now(SRI_LANKA), 0
        for r in db.find("soilReports", officerUid=o["uid"]):
            d = r["sentAt"].astimezone(SRI_LANKA)
            fees += r["visitFee"] if (d.year, d.month) == (today.year, today.month) else 0
        return {**o, "earnings": fees}

    @api.get("/farmers", response_model=list[AdminFarmer])
    def farmers(user: dict = Depends(admin)):
        return [farmer(f) for f in sorted(people.farmers(), key=lambda f: f["joinedAt"])]

    @api.post("/farmers/{uid}/{change}", response_model=AdminFarmer)
    def suspend(uid: str, change: Literal["suspend", "activate"], request: Request, user: dict = Depends(admin)):
        """A suspended farmer cannot use the API. The device keeps watering by its own rules."""
        f = people.farmer(uid)
        if f is None:
            raise HTTPException(404, "This farmer was not found.")
        f["suspended"] = change == "suspend"
        db.patch("users", uid, {"suspended": f["suspended"]})
        audit.write(request, user, "Suspended farmer" if f["suspended"] else "Activated farmer", "Farmers", f["name"])
        return farmer(f)

    @api.get("/officers", response_model=list[AdminOfficer])
    def officers(user: dict = Depends(admin)):
        """Newest application first."""
        return [officer(o) for o in db.find("officers", newest="appliedAt")]

    @api.get("/officers/{uid}/certificate", response_class=Response, responses={200: {"content": {"image/jpeg": {}}}})
    def certificate(uid: str, user: dict = Depends(admin)):
        photo = people.files.get(certificate_path(uid)) if (people.officer(uid) or {}).get("hasCertificate") else None
        if not photo:
            raise HTTPException(404, "There is no certificate.")
        return Response(photo, media_type="image/jpeg", headers={"Cache-Control": "private, no-store", "X-Content-Type-Options": "nosniff"})

    def decide(uid, request, user, jobs, status, reason=""):
        def work(tx):
            o = tx.get("officers", uid)
            if o is None:
                raise HTTPException(404, "This officer was not found.")
            if o["status"] != "pending":
                raise HTTPException(409, "This application was already answered.")
            tx.patch("officers", uid, {"status": status, "reason": reason})
            return o | {"status": status, "reason": reason}
        o = db.run(work)
        ok = status == "active"
        audit.write(request, user, "Approved officer" if ok else "Rejected officer", "Soil Officers", o["name"])
        notices.tell(jobs, uid, "booking", "You are now a soil officer" if ok else "Your application was not accepted", "Farmers can book you" if ok else reason, f"application-{uid}")
        return officer(o)

    @api.post("/officers/{uid}/approve", response_model=AdminOfficer)
    def approve(uid: str, request: Request, jobs: BackgroundTasks, user: dict = Depends(admin)):
        return decide(uid, request, user, jobs, "active")

    @api.post("/officers/{uid}/reject", response_model=AdminOfficer)
    def reject(uid: str, body: Reject, request: Request, jobs: BackgroundTasks, user: dict = Depends(admin)):
        return decide(uid, request, user, jobs, "rejected", body.reason)

    @api.get("/payments", response_model=list[AdminPayment])
    def payments(user: dict = Depends(admin)):
        """Newest first. Payments that were never finished are left out."""
        rows, names = [p for p in db.find("payments", newest="createdAt") if p["status"] not in ("pending", "cancelled")], {f["uid"]: f["name"] for f in people.farmers()}
        return [{"id": p["id"], "uid": p["uid"], "farmer": names.get(p["uid"]) or p["name"] or "Unknown farmer", "plan": p["plan"], "amount": p["amount"], "status": p["status"], "payhereRef": p.get("payhereRef"), "at": p.get("paidAt") or p["createdAt"]}
                for p in rows]

    @api.get("/crop-rules", response_model=list[CropRule])
    def crop_rules(user: dict = Depends(admin)):
        return list(rules.all().values())

    @api.post("/crop-rules", response_model=CropRule)
    def save_rule(body: RuleEdit, request: Request, user: dict = Depends(admin)):
        """Changes a crop, or adds a new one. The next crop advice already uses it."""
        new = body.model_dump() | {"moisture": list(body.moisture), "ph": list(body.ph), "avoidAfter": [c.strip() for c in body.avoidAfter if c.strip()]}
        old = next((r for k, r in rules.all().items() if k.lower() == body.crop.lower()), None)
        if old:
            rule = replace(old, **{**new, "crop": old.crop}, legume=body.family.lower() in LEGUMES)
        else:
            # The form has no temperature, days or doses. Those checks are then left out, not guessed.
            rule = Rule(**new, legume=body.family.lower() in LEGUMES, temp=None, days=None, tips="", compostKgPerHa=None, fertilizerKgPerHa=[], source="AgriNex admin", toCheck=["temp", "days", "fertilizer"])
        rules.save(rule)
        audit.write(request, user, "Updated crop rule" if old else "Added crop rule", "Crop Rules", rule.crop)
        return rule

    @api.post("/broadcast", response_model=Broadcast, status_code=201)
    def broadcast(body: NewBroadcast, request: Request, jobs: BackgroundTasks, user: dict = Depends(admin)):
        """Sends one message to all farmers, a district or a plan. Suspended farmers are left out."""
        everyone = [farmer(f) for f in people.farmers() if not f["suspended"]]
        to = [f["uid"] for f in everyone if body.target == "all" or f[body.target] == body.value]
        if not to:
            raise HTTPException(409, "No farmer matches this target.")
        b = {**body.model_dump(), "id": uuid4().hex, "sentAt": now(), "reached": len(to), "opened": 0}
        db.put("alerts", b["id"], b)
        for uid in to:
            notices.tell(jobs, uid, "alert", body.title, body.message, f"alert-{b['id']}")
        audit.write(request, user, "Sent broadcast", "Alerts", body.title)
        return b

    @api.get("/alerts", response_model=list[Broadcast])
    def alerts(user: dict = Depends(admin)):
        """Newest first."""
        return db.find("alerts", newest="sentAt", limit=200)

    @api.get("/audit", response_model=list[AuditRow])
    def log(user: dict = Depends(admin)):
        """Newest first."""
        return db.find("auditLog", newest="at", limit=audit.SHOW)

    return api
