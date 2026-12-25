"""Leaf photos sent to an expert (F53, F54 and A09).

The API talks to a store. The one here keeps everything in memory for development.
The Firestore and Cloud Storage version comes with the Firebase project.
"""
import base64
import binascii
import threading
from datetime import datetime, timezone
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field

from .auth import admin, signed_in
from .schemas import In

MAX_PHOTO = 2_000_000


class AskExpert(In):
    photo: str = Field(max_length=MAX_PHOTO * 4 // 3 + 4, description="JPEG, base64")
    disease: str = Field(max_length=60, description="First guess, empty when there is no model")
    confidence: int = Field(ge=0, le=100)
    second: str = Field("", max_length=60)
    secondConfidence: int = Field(0, ge=0, le=100)
    source: Literal["trained", "demo"]
    fieldName: str = Field("", max_length=60)
    question: str = Field("", max_length=500)
    # Only shown to the admin. With Firestore these come from the user's own profile.
    farmerName: str = Field("", max_length=60)
    district: str = Field("", max_length=40)


class FollowUp(In):
    question: str = Field(min_length=1, max_length=500)


class Answer(In):
    disease: str = Field(min_length=1, max_length=60)
    advice: str = Field(min_length=1, max_length=2000)


class Expert(BaseModel):
    disease: str
    advice: str
    answeredAt: datetime


class Scan(BaseModel):
    id: str
    status: Literal["expert", "watching"]
    disease: str
    confidence: int
    second: str
    secondConfidence: int
    source: str
    fieldName: str
    question: str
    createdAt: datetime
    expertAnswer: Expert | None = None


class AdminScan(Scan):
    farmerName: str
    district: str


class MemoryStore:
    LIMIT = 200

    def __init__(self):
        self.scans: dict[str, dict] = {}
        self.lock = threading.Lock()

    def add(self, scan):
        with self.lock:
            while len(self.scans) >= self.LIMIT:
                self.scans.pop(next(iter(self.scans)))
            self.scans[scan["id"]] = scan

    def get(self, id):
        return self.scans.get(id)

    def update(self, id, **change):
        with self.lock:
            self.scans[id] = {**self.scans[id], **change}
            return self.scans[id]

    def all(self):
        return sorted(self.scans.values(), key=lambda s: s["createdAt"])


def read_photo(text: str) -> bytes:
    try:
        photo = base64.b64decode(text, validate=True)
    except binascii.Error:
        raise HTTPException(422, "The photo could not be read.")
    if not photo.startswith(b"\xff\xd8\xff"):
        raise HTTPException(422, "The photo must be a JPEG.")
    if len(photo) > MAX_PHOTO:
        raise HTTPException(413, "The photo is too large.")
    return photo


def routes(store: MemoryStore | None, notices=None, audit=None) -> APIRouter:
    api = APIRouter(tags=["Leaf Doctor expert"])

    def ready():
        if store is None:
            raise HTTPException(501, "Expert answers are not connected yet.")
        return store

    def own(id: str, user: dict):
        scan = ready().get(id)
        # The same answer for "not yours" and "not there", so ids cannot be tried out.
        if scan is None or (scan["uid"] != user["uid"] and user["role"] != "admin"):
            raise HTTPException(404, "This scan was not found.")
        return scan

    @api.post("/v1/scans", response_model=Scan, status_code=201)
    def ask_expert(body: AskExpert, user: dict = Depends(signed_in)):
        db = ready()
        scan = {**body.model_dump(exclude={"photo"}), "photo": read_photo(body.photo), "id": uuid4().hex, "uid": user["uid"],
                "status": "expert", "createdAt": datetime.now(timezone.utc), "expertAnswer": None}
        db.add(scan)
        return scan

    @api.get("/v1/scans", response_model=list[Scan])
    def my_scans(user: dict = Depends(signed_in)):
        return [s for s in ready().all() if s["uid"] == user["uid"]]

    @api.get("/v1/scans/{id}/photo", response_class=Response, responses={200: {"content": {"image/jpeg": {}}}})
    def photo(id: str, user: dict = Depends(signed_in)):
        return Response(own(id, user)["photo"], media_type="image/jpeg", headers={"Cache-Control": "private, max-age=3600", "X-Content-Type-Options": "nosniff"})

    @api.post("/v1/scans/{id}/follow-up", response_model=Scan)
    def follow_up(id: str, body: FollowUp, user: dict = Depends(signed_in)):
        own(id, user)
        return store.update(id, question=body.question, status="expert", expertAnswer=None)

    @api.get("/v1/admin/scans", response_model=list[AdminScan])
    def waiting(user: dict = Depends(admin)):
        """Scans that wait for an answer, oldest first."""
        return [s for s in ready().all() if s["status"] == "expert"]

    @api.post("/v1/admin/scans/{id}/answer", response_model=AdminScan)
    def answer(id: str, body: Answer, request: Request, jobs: BackgroundTasks, user: dict = Depends(admin)):
        scan = own(id, user)
        if scan["status"] != "expert":
            raise HTTPException(409, "This scan already has an answer.")
        if audit:
            audit.write(request, user, "Answered scan", "Leaf Doctor", f"{body.disease} · {scan['farmerName'] or 'Unknown farmer'}")
        if notices:
            notices.tell(jobs, scan["uid"], "expert", "Answer from an agriculture expert", body.disease, f"scan-{id}")
        return store.update(id, status="watching", expertAnswer={**body.model_dump(), "answeredAt": datetime.now(timezone.utc)})

    return api
