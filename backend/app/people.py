"""Farmer profiles and soil officers (F09, F41, O01–O03, O13).

Kept in `users/{uid}` and `officers/{uid}`. A farmer has one field for now, so it is part of `users`.
"""
import json
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .auth import signed_in
from .payments import add_months
from .scans import MAX_PHOTO, read_photo
from .schemas import In

SEED = Path(__file__).parents[2] / "seed" / "demo.json"


def now() -> datetime:
    return datetime.now(timezone.utc)


class Profile(In):
    name: str = Field(min_length=1, max_length=60)
    phone: str = Field("", max_length=20, description="Sri Lankan mobile number. An SMS sign-in has its own, proven number, so this one is then ignored.")
    district: str = Field(min_length=1, max_length=40)
    landAcres: float = Field(gt=0, le=1000)
    lastCrop: str = Field("", max_length=40)


class SavedProfile(BaseModel):
    name: str
    phone: str
    district: str
    landAcres: float
    lastCrop: str = ""
    deviceId: str | None = None
    fieldName: str = "Field 1"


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
    def __init__(self, db, files, owners=None):
        self.db, self.files, self.owners = db, files, owners

    def seed(self, path: Path = SEED):
        """The sample people. They are marked `sample`, and the admin panel shows that."""
        data = json.loads(path.read_text(encoding="utf8"))
        for uid, name in data["admins"].items():
            self.db.put("admins", uid, {"name": name})
        for f in data["farmers"]:
            f = dict(f)
            plan = {"plan": f.pop("plan"), "planYearly": False, "planRenewsAt": add_months(now(), 1)}
            self.db.put("users", f["uid"], {"role": "farmer", "deviceId": None, "fieldName": "Field 1", **f, **plan, "suspended": False, "joinedAt": now(), "sample": True})
        for o in data["officers"]:
            self.db.put("officers", o["uid"], {"rating": None, "reviews": 0, "visits": 0, "photo": "", "reason": "", **o, "appliedAt": now(), "sample": True, "hasCertificate": False})

    def farmer(self, uid: str) -> dict | None:
        """A user record without a profile (only a plan) is not a farmer yet."""
        f = self.db.get("users", uid)
        return f if f and f.get("name") else None

    def farmers(self) -> list[dict]:
        return [f for f in self.db.find("users", role="farmer") if f.get("name")]

    def officer(self, uid: str) -> dict | None:
        return self.db.get("officers", uid)

    def suspended(self, uid: str) -> bool:
        return bool((self.db.get("users", uid) or {}).get("suspended"))

    def save_profile(self, uid: str, phone: str, body: Profile):
        def work(tx):
            old = tx.get("users", uid) or {}
            first = {} if old.get("name") else {"role": "farmer", "deviceId": None, "fieldName": "Field 1", "suspended": False, "joinedAt": now(), "sample": False}
            tx.patch("users", uid, {**first, **body.model_dump(), "phone": phone, "uid": uid})
        self.db.run(work)

    def link_device(self, uid: str, body: Device):
        def work(tx):
            me = tx.get("users", uid)
            if not me or not me.get("name"):
                raise HTTPException(409, "Please fill in your profile first.")
            if any(f["uid"] != uid for f in tx.find("users", deviceId=body.deviceId)):
                raise HTTPException(409, "This device belongs to another farmer. Please contact AgriNex.")
            tx.patch("users", uid, body.model_dump())
            return me["deviceId"]
        old = self.db.run(work)
        if self.owners:
            if old and old != body.deviceId:
                self.owners.set(old, None)
            self.owners.set(body.deviceId, uid)


def certificate_path(uid: str) -> str:
    return f"certificates/{uid}/certificate.jpg"


def phone_of(user: dict, typed: str) -> str:
    """Google and email accounts have no number, so the person types it. Nobody proved it: show it, never trust it as identity."""
    if user.get("phone"):
        return user["phone"]
    digits = re.sub(r"\D", "", typed)
    digits = re.sub(r"^(94|0)", "", digits)
    if not re.fullmatch(r"7\d{8}", digits):
        raise HTTPException(422, "Please enter a mobile number like 77 123 4567.")
    return "0" + digits


def routes(store: People, taken) -> APIRouter:
    api = APIRouter(tags=["Farmers and officers"])

    @api.get("/v1/profile", response_model=SavedProfile)
    def my_profile(user: dict = Depends(signed_in)):
        """For a farmer who signs in on a new phone."""
        f = store.farmer(user["uid"])
        if f is None:
            raise HTTPException(404, "There is no profile yet.")
        return f

    @api.post("/v1/profile", status_code=204)
    def save_profile(body: Profile, user: dict = Depends(signed_in)):
        store.save_profile(user["uid"], phone_of(user, body.phone), body)

    @api.post("/v1/device", status_code=204)
    def link_device(body: Device, user: dict = Depends(signed_in)):
        """After the QR code was scanned. A device has only one farmer."""
        store.link_device(user["uid"], body)

    @api.get("/v1/officers", response_model=list[Officer])
    def officers(district: str = "", user: dict = Depends(signed_in)):
        """Approved officers. `taken` has the times that are already booked."""
        return [{**o, "taken": taken(o["uid"])} for o in store.db.find("officers", status="active") if not district or o["district"] == district]

    @api.get("/v1/officer/me", response_model=OwnOfficer)
    def my_officer(user: dict = Depends(signed_in)):
        o = store.officer(user["uid"])
        if o is None:
            raise HTTPException(404, "There is no soil officer with this account. Please apply first.")
        return o

    @api.post("/v1/officer/apply", response_model=OwnOfficer, status_code=201)
    def apply(body: Apply, user: dict = Depends(signed_in)):
        uid, photo = user["uid"], read_photo(body.certificate)

        def free(old):
            if old and old["status"] != "rejected":
                raise HTTPException(409, "You already applied with this account.")

        def work(tx):
            free(tx.get("officers", uid))
            o = {**body.model_dump(exclude={"certificate"}), "hasCertificate": True, "phone": phone_of(user, body.phone), "uid": uid, "status": "pending", "reason": "",
                 "rating": None, "reviews": 0, "visits": 0, "photo": "", "appliedAt": now(), "sample": False}
            tx.put("officers", uid, o)
            return o
        free(store.officer(uid))  # before the upload, so a second try cannot replace the photo
        store.files.put(certificate_path(uid), photo)
        return store.db.run(work)

    @api.post("/v1/officer/profile", response_model=OwnOfficer)
    def edit(body: OfficerEdit, user: dict = Depends(signed_in)):
        """Name, district and qualification were checked by an admin, so they stay."""
        def work(tx):
            o = tx.get("officers", user["uid"])
            if o is None or o["status"] != "active":
                raise HTTPException(403, "Only an approved soil officer can do this.")
            tx.patch("officers", user["uid"], body.model_dump())
            return o | body.model_dump()
        return store.db.run(work)

    return api
