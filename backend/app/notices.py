"""Notifications (F57) and push messages."""
import logging
from datetime import datetime, timezone
from typing import Literal
from uuid import uuid4

import google.auth
from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from google.auth.transport.requests import AuthorizedSession
from pydantic import BaseModel, Field

from .auth import signed_in
from .schemas import In

log = logging.getLogger("agrinex")
Type = Literal["watering", "soil", "offline", "disease", "payment", "expert", "report", "booking", "alert"]


class Notice(BaseModel):
    id: str
    type: Type
    title: str
    detail: str
    at: datetime
    read: bool


class PushToken(In):
    token: str = Field(min_length=10, max_length=4096)
    # The alerts that are switched on in Settings (F66).
    alerts: list[Type] = Field(max_length=10)


class Read(In):
    ids: list[str] = Field(max_length=200)


class Fcm:
    """Sends through Firebase Cloud Messaging with the service account of Cloud Run."""

    def __init__(self, project: str):
        self.url = f"https://fcm.googleapis.com/v1/projects/{project}/messages:send"
        self._session = None

    def send(self, token: str, notice: dict) -> bool:
        """False when the phone no longer has the app."""
        if self._session is None:
            credentials, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/firebase.messaging"])
            self._session = AuthorizedSession(credentials)
        r = self._session.post(self.url, timeout=10, json={"message": {
            "token": token, "notification": {"title": notice["title"], "body": notice["detail"]},
            "data": {"id": notice["id"], "type": notice["type"]}}})
        if r.status_code == 404:
            return False
        r.raise_for_status()
        return True


class Notices:
    """In memory for development. Firestore `notifications/{uid}/items` comes with the Firebase project."""
    KEEP = 100

    def __init__(self, sender=None):
        self.items: dict[str, list[dict]] = {}
        self.tokens: dict[str, dict[str, set]] = {}
        self.sender = sender

    def add(self, uid: str, type: str, title: str, detail: str, id: str | None = None) -> dict:
        notice = {"id": id or uuid4().hex, "type": type, "title": title, "detail": detail, "at": datetime.now(timezone.utc), "read": False}
        mine = self.items.get(uid, [])
        self.items[uid] = [notice, *(n for n in mine if n["id"] != notice["id"])][:self.KEEP]
        return notice

    def push(self, uid: str, notice: dict):
        """Answers to something the person asked for always go out."""
        for token, alerts in list(self.tokens.get(uid, {}).items()):
            if self.sender is None or (notice["type"] not in ("expert", "report", "booking", "alert") and notice["type"] not in alerts):
                continue
            try:
                if not self.sender.send(token, notice):
                    self.tokens[uid].pop(token, None)
            except Exception:
                # A payment or an answer must not fail because of a push message.
                log.exception("Push message was not sent")

    def tell(self, jobs: BackgroundTasks, uid: str, type: str, title: str, detail: str, id: str | None = None):
        jobs.add_task(self.push, uid, self.add(uid, type, title, detail, id))


def routes(store: Notices | None) -> APIRouter:
    api = APIRouter(tags=["Notifications"])

    def ready():
        if store is None:
            raise HTTPException(501, "Notifications are not connected yet.")
        return store

    @api.get("/v1/notifications", response_model=list[Notice])
    def mine(user: dict = Depends(signed_in)):
        """Newest first."""
        return ready().items.get(user["uid"], [])

    @api.post("/v1/notifications/read", status_code=204)
    def read(body: Read, user: dict = Depends(signed_in)):
        for n in ready().items.get(user["uid"], []):
            if n["id"] in body.ids:
                n["read"] = True

    @api.post("/v1/push-token", status_code=204)
    def push_token(body: PushToken, user: dict = Depends(signed_in)):
        """Called after sign-in and when the alert settings change."""
        db = ready()
        for uid, tokens in db.tokens.items():
            if uid != user["uid"]:
                tokens.pop(body.token, None)  # another person signed in on this phone
        db.tokens.setdefault(user["uid"], {})[body.token] = set(body.alerts)

    @api.post("/v1/push-token/remove", status_code=204)
    def forget(body: PushToken, user: dict = Depends(signed_in)):
        """Called at sign-out."""
        ready().tokens.get(user["uid"], {}).pop(body.token, None)

    return api
