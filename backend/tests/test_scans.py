import base64

import pytest
from app import scans
from app.config import Settings
from app.main import create_app
from fastapi.testclient import TestClient

JPEG = b"\xff\xd8\xff\xe0" + b"leaf" * 10
BODY = {"photo": base64.b64encode(JPEG).decode(), "disease": "Potato Early Blight", "confidence": 54, "second": "Potato Late Blight", "secondConfidence": 39, "source": "demo", "farmerName": "Test Farmer", "district": "Kandy"}
A, B, ADMIN = {"X-Dev-User": "a"}, {"X-Dev-User": "b"}, {"X-Dev-User": "boss", "X-Dev-Role": "admin"}


@pytest.fixture
def c():
    return TestClient(create_app(Settings({"DUMMY_AUTH": "true"})))


def send(c, who=A, **change):
    return c.post("/v1/scans", json={**BODY, **change}, headers=who)


def test_from_question_to_answer(c):
    id = send(c).json()["id"]
    assert c.get("/v1/scans", headers=A).json()[0]["status"] == "expert"
    waiting = c.get("/v1/admin/scans", headers=ADMIN).json()
    assert [s["farmerName"] for s in waiting] == ["Test Farmer"]
    assert c.get(f"/v1/scans/{id}/photo", headers=ADMIN).content == JPEG
    reply = {"disease": "Potato Early Blight", "advice": "Remove the leaves."}
    assert c.post(f"/v1/admin/scans/{id}/answer", json=reply, headers=ADMIN).status_code == 200
    mine = c.get("/v1/scans", headers=A).json()[0]
    assert mine["status"] == "watching" and mine["expertAnswer"]["advice"] == "Remove the leaves."
    assert c.get("/v1/admin/scans", headers=ADMIN).json() == []
    assert c.post(f"/v1/admin/scans/{id}/answer", json=reply, headers=ADMIN).status_code == 409
    assert c.post(f"/v1/scans/{id}/follow-up", json={"question": "And now?"}, headers=A).json()["status"] == "expert"
    assert c.get("/v1/admin/scans", headers=ADMIN).json()[0]["question"] == "And now?"


def test_farmers_cannot_see_each_other(c):
    id = send(c).json()["id"]
    assert c.get("/v1/scans", headers=B).json() == []
    assert c.get(f"/v1/scans/{id}/photo", headers=B).status_code == 404
    assert c.post(f"/v1/scans/{id}/follow-up", json={"question": "x"}, headers=B).status_code == 404


def test_only_an_admin_can_review(c):
    id = send(c).json()["id"]
    for who in (A, {"X-Dev-Role": "officer"}, {"X-Dev-Role": "root"}):
        assert c.get("/v1/admin/scans", headers=who).status_code == 403
        assert c.post(f"/v1/admin/scans/{id}/answer", json={"disease": "x", "advice": "y"}, headers=who).status_code == 403


def test_bad_photos(c, monkeypatch):
    assert send(c, photo="not base64!").status_code == 422
    assert send(c, photo=base64.b64encode(b"<svg onload=x>").decode()).status_code == 422
    assert send(c, confidence=101).status_code == 422
    monkeypatch.setattr(scans, "MAX_PHOTO", 10)
    assert send(c).status_code == 413


def test_dev_headers_do_nothing_with_real_sign_in(locked):
    assert locked.get("/v1/admin/scans", headers=ADMIN).status_code == 401


def test_not_connected_without_the_dev_store(locked, monkeypatch):
    from app import auth
    monkeypatch.setattr(auth, "verify", lambda *_: {"sub": "u1", "role": "admin", "iss": "https://securetoken.google.com/test-project"})
    assert locked.get("/v1/admin/scans", headers={"Authorization": "Bearer x"}).status_code == 501


def test_old_scans_are_dropped():
    store = scans.MemoryStore()
    store.LIMIT = 2
    for i in "abc":
        store.add({"id": i, "createdAt": i})
    assert [s["id"] for s in store.all()] == ["b", "c"]
