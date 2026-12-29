"""Notifications (F57) and push messages."""
import hashlib
import logging
from datetime import datetime, timezone
from typing import Literal
from uuid import uuid4

import google.auth
from fastapi import APIRouter, BackgroundTasks, Depends
from google.auth.transport.requests import AuthorizedSession
from pydantic import BaseModel, Field

from .auth import signed_in
from .db import good_id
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
    """Kept in `notifications/{uid}/items`. The phones for push messages are in `pushTokens`."""
    KEEP = 100

    def __init__(self, db, sender=None):
        self.db, self.sender = db, sender

    @staticmethod
    def _of(uid: str) -> str:
        return f"notifications/{uid}/items"

    def list(self, uid: str) -> "list[dict]":
        """Newest first."""
        return self.db.find(self._of(uid), newest="at", limit=self.KEEP)

    def add(self, uid: str, type: str, title: str, detail: str, id: str | None = None) -> dict:
        """The same id again replaces the old message."""
        notice = {"id": id or uuid4().hex, "type": type, "title": title, "detail": detail, "at": datetime.now(timezone.utc), "read": False}
        self.db.put(self._of(uid), notice["id"], notice)
        return notice

    def read(self, uid: str, ids: "list[str]"):
        def work(tx):
            new = [n for n in (tx.get(self._of(uid), id) for id in sorted(set(ids)) if good_id(id)) if n and not n["read"]]
            # Count who opened a message from the admin.
            alerts = [a for a in (tx.get("alerts", n["id"][6:]) for n in new if n["id"].startswith("alert-")) if a]
            for n in new:
                tx.patch(self._of(uid), n["id"], {"read": True})
            for a in alerts:
                tx.patch("alerts", a["id"], {"opened": a["opened"] + 1})
        self.db.run(work)

    @staticmethod
    def _key(token: str) -> str:
        return hashlib.sha256(token.encode()).hexdigest()

    def add_phone(self, uid: str, token: str, alerts):
        """One record for each phone, so a phone never belongs to two people."""
        self.db.put("pushTokens", self._key(token), {"uid": uid, "token": token, "alerts": sorted(alerts)})

    def remove_phone(self, uid: str, token: str):
        if (self.db.get("pushTokens", self._key(token)) or {}).get("uid") == uid:
            self.db.delete("pushTokens", self._key(token))

    def phones(self, uid: str) -> "list[dict]":
        return self.db.find("pushTokens", uid=uid)

    def push(self, uid: str, notice: dict):
        """Answers to something the person asked for always go out."""
        if self.sender is None:
            return
        try:
            for p in self.phones(uid):
                if notice["type"] in ("expert", "report", "booking", "alert") or notice["type"] in p["alerts"]:
                    try:
                        if not self.sender.send(p["token"], notice):
                            self.remove_phone(uid, p["token"])
                    except Exception:
                        log.exception("Push message was not sent")
        except Exception:
            # A payment or an answer must not fail because of a push message.
            log.exception("The phones could not be read")

    def tell(self, jobs: BackgroundTasks, uid: str, type: str, title: str, detail: str, id: str | None = None):
        jobs.add_task(self.push, uid, self.add(uid, type, title, detail, id))


def routes(store: Notices) -> APIRouter:
    api = APIRouter(tags=["Notifications"])

    @api.get("/v1/notifications", response_model=list[Notice])
    def mine(user: dict = Depends(signed_in)):
        """Newest first."""
        return store.list(user["uid"])

    @api.post("/v1/notifications/read", status_code=204)
    def read(body: Read, user: dict = Depends(signed_in)):
        store.read(user["uid"], body.ids)

    @api.post("/v1/push-token", status_code=204)
    def push_token(body: PushToken, user: dict = Depends(signed_in)):
        """Called after sign-in and when the alert settings change."""
        store.add_phone(user["uid"], body.token, body.alerts)

    @api.post("/v1/push-token/remove", status_code=204)
    def forget(body: PushToken, user: dict = Depends(signed_in)):
        """Called at sign-out."""
        store.remove_phone(user["uid"], body.token)

    return api
