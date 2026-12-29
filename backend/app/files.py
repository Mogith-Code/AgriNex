"""Photos: Cloud Storage, or memory for development. Paths are the same as in firebase/storage.rules."""
import threading
from urllib.parse import quote

import google.auth
from fastapi import HTTPException
from google.auth.transport.requests import AuthorizedSession


class MemoryFiles:
    LIMIT = 200

    def __init__(self):
        self._files: dict[str, bytes] = {}
        self._lock = threading.Lock()

    def put(self, path: str, photo: bytes):
        with self._lock:
            while len(self._files) >= self.LIMIT:
                self._files.pop(next(iter(self._files)))
            self._files[path] = photo

    def get(self, path: str) -> bytes | None:
        return self._files.get(path)


class NoFiles:
    """Real sign-in, but STORAGE_BUCKET is not set yet."""

    def put(self, path, photo):
        raise HTTPException(501, "Photo storage is not connected yet.")

    def get(self, path):
        return None


class CloudFiles:
    URL = "https://storage.googleapis.com"

    def __init__(self, bucket: str, session=None):
        self.bucket, self._session, self._lock = bucket, session, threading.Lock()

    @property
    def _http(self):
        with self._lock:
            if self._session is None:
                credentials, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/devstorage.read_write"])
                self._session = AuthorizedSession(credentials)
            return self._session

    def put(self, path, photo):
        r = self._http.post(f"{self.URL}/upload/storage/v1/b/{self.bucket}/o", params={"uploadType": "media", "name": path}, data=photo, headers={"Content-Type": "image/jpeg"}, timeout=30)
        r.raise_for_status()

    def get(self, path):
        r = self._http.get(f"{self.URL}/storage/v1/b/{self.bucket}/o/{quote(path, safe='')}", params={"alt": "media"}, timeout=30)
        if r.status_code == 404:
            return None
        r.raise_for_status()
        return r.content
