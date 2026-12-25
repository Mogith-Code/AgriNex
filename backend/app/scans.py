"""Leaf photos sent to an expert (F53, F54 and A09).

Kept in `scans`. The photo is a file: leaves/{uid}/{id}.jpg
"""
import base64
import binascii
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
    # Only shown to the admin. The saved profile is used when there is one.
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


def routes(db, files, notices, audit) -> APIRouter:
    api = APIRouter(tags=["Leaf Doctor expert"])

    def own(id: str, user: dict, tx=None):
        scan = (tx or db).get("scans", id)
        # The same answer for "not yours" and "not there", so ids cannot be tried out.
        if scan is None or (scan["uid"] != user["uid"] and user["role"] != "admin"):
            raise HTTPException(404, "This scan was not found.")
        return scan

    def change(id: str, user: dict, check, **new) -> dict:
        def work(tx):
            scan = own(id, user, tx)
            check(scan)
            tx.patch("scans", id, new)
            return scan | new
        return db.run(work)

    def path(scan) -> str:
        return f"leaves/{scan['uid']}/{scan['id']}.jpg"

    @api.post("/v1/scans", response_model=Scan, status_code=201)
    def ask_expert(body: AskExpert, user: dict = Depends(signed_in)):
        photo, me = read_photo(body.photo), db.get("users", user["uid"]) or {}
        scan = {**body.model_dump(exclude={"photo"}), "id": uuid4().hex, "uid": user["uid"], "status": "expert", "createdAt": datetime.now(timezone.utc), "expertAnswer": None}
        scan |= {"farmerName": me.get("name") or body.farmerName, "district": me.get("district") or body.district}
        files.put(path(scan), photo)
        db.put("scans", scan["id"], scan)
        return scan

    @api.get("/v1/scans", response_model=list[Scan])
    def my_scans(user: dict = Depends(signed_in)):
        return sorted(db.find("scans", uid=user["uid"]), key=lambda s: s["createdAt"])

    @api.get("/v1/scans/{id}/photo", response_class=Response, responses={200: {"content": {"image/jpeg": {}}}})
    def photo(id: str, user: dict = Depends(signed_in)):
        found = files.get(path(own(id, user)))
        if found is None:
            raise HTTPException(404, "This photo was not found.")
        return Response(found, media_type="image/jpeg", headers={"Cache-Control": "private, max-age=3600", "X-Content-Type-Options": "nosniff"})

    @api.post("/v1/scans/{id}/follow-up", response_model=Scan)
    def follow_up(id: str, body: FollowUp, user: dict = Depends(signed_in)):
        return change(id, user, lambda scan: None, question=body.question, status="expert", expertAnswer=None)

    @api.get("/v1/admin/scans", response_model=list[AdminScan])
    def waiting(user: dict = Depends(admin)):
        """Scans that wait for an answer, oldest first."""
        return sorted(db.find("scans", status="expert"), key=lambda s: s["createdAt"])

    @api.post("/v1/admin/scans/{id}/answer", response_model=AdminScan)
    def answer(id: str, body: Answer, request: Request, jobs: BackgroundTasks, user: dict = Depends(admin)):
        def waiting_for_answer(scan):
            if scan["status"] != "expert":
                raise HTTPException(409, "This scan already has an answer.")
        scan = change(id, user, waiting_for_answer, status="watching", expertAnswer={**body.model_dump(), "answeredAt": datetime.now(timezone.utc)})
        audit.write(request, user, "Answered scan", "Leaf Doctor", f"{body.disease} · {scan['farmerName'] or 'Unknown farmer'}")
        notices.tell(jobs, scan["uid"], "expert", "Answer from an agriculture expert", body.disease, f"scan-{id}")
        return scan

    return api
