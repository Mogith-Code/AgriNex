"""Tells the Realtime Database who owns a device, so its rules let only that farmer read and control it."""
import google.auth
from google.auth.transport.requests import AuthorizedSession


class DeviceOwners:
    def __init__(self, url: str, session=None):
        self.url, self._session = url.rstrip("/"), session

    def set(self, device: str, uid: str | None):
        if self._session is None:
            credentials, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/firebase.database", "https://www.googleapis.com/auth/userinfo.email"])
            self._session = AuthorizedSession(credentials)
        r = self._session.put(f"{self.url}/devices/{device}/ownerUid.json", json=uid, timeout=10)
        r.raise_for_status()
