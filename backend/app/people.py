"""Farmer profiles and soil officers (F09, F41, O01–O03, O13).

In memory for development. Firestore `users`, `fields`, `devices` and `officers` come with the Firebase project.
"""
import json
import threading
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .auth import signed_in
from .scans import MAX_PHOTO, read_photo
from .schemas import In

SEED = Path(__file__).parents[2] / "seed" / "demo.json"


def now() -> datetime:
    return datetime.now(timezone.utc)


class Profile(In):
    name: str = Field(min_length=1, max_length=60)
    phone: str = Field("", max_length=20, description="Ignored with real sign-in. The number then comes from the token.")
    district: str = Field(min_length=1, max_length=40)
    landAcres: float = Field(gt=0, le=1000)
    lastCrop: str = Field("", max_length=40)


class Device(In):
    deviceId: str = Field(pattern=r"^AGX-\d{4}$")
    fieldName: str = Field(min_length=1, max_length=60)


class Apply(In):
    name: str = Field(min_length=1, max_length=60)
    phone: str = Field("", max_length=20)
    district: str = Field(min_length=1, max_length=40)
    areas: str = Field(min_length=1, max_length=200)
    qualification: str = Field(min_length=1, max_length=100)
    visitFee: int = Field(gt=0, le=20000)
    certificate: str = Field(max_length=MAX_PHOTO * 4 // 3 + 4, description="Photo of the qualification, JPEG, base64. Only the admin sees it.")


class OfficerEdit(In):
    areas: str = Field(min_length=1, max_length=200)
    visitFee: int = Field(gt=0, le=20000)


class Officer(BaseModel):
    """What farmers see. No phone number."""
    uid: str
    name: str
    district: str
    areas: str
    visitFee: int
    rating: float | None = None
    reviews: int = 0
    photo: str = ""
    taken: list[str] = []


class OwnOfficer(Officer):
    phone: str
    qualification: str
    status: Literal["pending", "active", "rejected"]
    reason: str = ""
    visits: int = 0
    appliedAt: datetime


class People:
    def __init__(self, seed: Path | None = None):
        self.farmers: dict[str, dict] = {}
        self.officers: dict[str, dict] = {}
        self.admins: dict[str, str] = {}
        self.sample_plans: dict[str, str] = {}
        self.lock = threading.RLock()
        if seed and seed.exists():
            data = json.loads(seed.read_text(encoding="utf8"))
            self.admins = data["admins"]
            for f in data["farmers"]:
                f = dict(f)
                self.sample_plans[f["uid"]] = f.pop("plan")
                self.farmers[f["uid"]] = {"deviceId": None, "fieldName": "Field 1", **f, "suspended": False, "joinedAt": now(), "sample": True}
            for o in data["officers"]:
                self.officers[o["uid"]] = {"rating": None, "reviews": 0, "visits": 0, "photo": "", "reason": "", **o, "appliedAt": now(), "sample": True}

    def suspended(self, uid: str) -> bool:
        return bool(self.farmers.get(uid, {}).get("suspended"))

    def save_profile(self, uid: str, phone: str, body: Profile) -> dict:
        with self.lock:
            old = self.farmers.get(uid, {"deviceId": None, "fieldName": "Field 1", "suspended": False, "joinedAt": now(), "sample": False})
            self.farmers[uid] = {**old, **body.model_dump(), "phone": phone, "uid": uid}
            return self.farmers[uid]

    def link_device(self, uid: str, body: Device):
        with self.lock:
            if any(f["deviceId"] == body.deviceId and u != uid for u, f in self.farmers.items()):
                raise HTTPException(409, "This device belongs to another farmer. Please contact AgriNex.")
            self.farmers[uid] |= {"deviceId": body.deviceId, "fieldName": body.fieldName}


def phone_of(user: dict, typed: str) -> str:
    return user.get("phone") or typed


def routes(store: People | None, taken) -> APIRouter:
    api = APIRouter(tags=["Farmers and officers"])

    def ready():
        if store is None:
            raise HTTPException(501, "Farmer and officer records are not connected yet.")
        return store

    @api.post("/v1/profile", status_code=204)
    def save_profile(body: Profile, user: dict = Depends(signed_in)):
        ready().save_profile(user["uid"], phone_of(user, body.phone), body)

    @api.post("/v1/device", status_code=204)
    def link_device(body: Device, user: dict = Depends(signed_in)):
        """After the QR code was scanned. A device has only one farmer."""
        if user["uid"] not in ready().farmers:
            raise HTTPException(409, "Please fill in your profile first.")
        store.link_device(user["uid"], body)

    @api.get("/v1/officers", response_model=list[Officer])
    def officers(district: str = "", user: dict = Depends(signed_in)):
        """Approved officers. `taken` has the times that are already booked."""
        return [{**o, "taken": taken(o["uid"])} for o in ready().officers.values() if o["status"] == "active" and (not district or o["district"] == district)]

    @api.get("/v1/officer/me", response_model=OwnOfficer)
    def my_officer(user: dict = Depends(signed_in)):
        o = ready().officers.get(user["uid"])
        if o is None:
            raise HTTPException(404, "There is no soil officer with this number. Please apply first.")
        return o

    @api.post("/v1/officer/apply", response_model=OwnOfficer, status_code=201)
    def apply(body: Apply, user: dict = Depends(signed_in)):
        db, certificate = ready(), read_photo(body.certificate)
        with db.lock:
            old = db.officers.get(user["uid"])
            if old and old["status"] != "rejected":
                raise HTTPException(409, "You already applied with this number.")
            o = db.officers[user["uid"]] = {**body.model_dump(), "certificate": certificate, "phone": phone_of(user, body.phone), "uid": user["uid"], "status": "pending", "reason": "",
                                            "rating": None, "reviews": 0, "visits": 0, "photo": "", "appliedAt": now(), "sample": False}
        return o

    @api.post("/v1/officer/profile", response_model=OwnOfficer)
    def edit(body: OfficerEdit, user: dict = Depends(signed_in)):
        """Name, district and qualification were checked by an admin, so they stay."""
        o = ready().officers.get(user["uid"])
        if o is None or o["status"] != "active":
            raise HTTPException(403, "Only an approved soil officer can do this.")
        o |= body.model_dump()
        return o

    return api
