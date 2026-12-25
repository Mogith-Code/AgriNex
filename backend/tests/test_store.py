"""The database layer and what happens when Google Cloud does not answer. Runs on memory and on the Firestore emulator."""
import os
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

import pytest
from app import payments as pay
from app.bookings import SRI_LANKA
from app.config import Settings
from app.files import CloudFiles, MemoryFiles, NoFiles
from app.main import create_app
from app.owners import DeviceOwners
from app.people import Device, People
from conftest import dev, new_db
from fastapi import HTTPException
from fastapi.testclient import TestClient
from google.api_core.exceptions import ServiceUnavailable

T = datetime(2027, 1, 1, tzinfo=timezone.utc)
OK = {"iss": "https://securetoken.google.com/test-project", "sub": "u"}


def test_records():
    db = new_db()
    assert db.get("c", "x") is None and db.find("c") == []
    db.patch("c", "a", {"n": 1, "at": T, "list": [1, 2], "x": None})
    db.patch("c", "a", {"n": 2})
    db.put("c", "b", {"n": 2, "at": T + timedelta(days=1)})
    assert db.get("c", "a") == {"n": 2, "at": T, "list": [1, 2], "x": None}
    assert [d["at"] for d in db.find("c", newest="at")] == [T + timedelta(days=1), T]
    assert len(db.find("c", newest="at", limit=1)) == 1 and len(db.find("c", newest="at", n=2)) == 2 and db.find("c", n=9) == []
    db.put("c/a/items", "i", {"k": 1})
    assert db.find("c/a/items") == [{"k": 1}] and len(db.find("c")) == 2
    db.delete("c", "a")
    assert db.get("c", "a") is None


@pytest.mark.parametrize("id", ["", "a/b", "a/items/b", ".", "..", "__x__", None])
def test_ids_from_a_request_cannot_point_somewhere_else(id):
    db = new_db()
    db.put("a", "items", {"n": 1})
    assert db.get("a", id) is None


def test_all_or_nothing():
    db = new_db()
    db.put("c", "a", {"n": 1})

    def work(tx):
        assert tx.get("c", "a")["n"] == 1
        tx.patch("c", "a", {"n": 2})
        raise HTTPException(409, "no")
    with pytest.raises(HTTPException):
        db.run(work)
    assert db.get("c", "a") == {"n": 1}


def test_two_people_cannot_get_the_same_time():
    c = dev()
    day = (datetime.now(SRI_LANKA) + timedelta(days=4)).date().isoformat()
    who = ["farmer-1", "sample-asvinitha", "sample-rubashalini"]
    go = lambda uid: c.post("/v1/bookings", headers={"X-Dev-User": uid}, json={"officerUid": "officer-1", "day": day, "time": "9:00 AM", "fieldName": "F", "fieldAcres": 1}).status_code  # noqa: E731
    with ThreadPoolExecutor(3) as x:
        assert sorted(x.map(go, who)) == [201, 409, 409]


def test_a_payment_message_that_comes_twice_at_once_counts_once():
    a = pay.Accounts(new_db())
    a.db.put("payments", "p", {"id": "p", "uid": "u", "plan": "Smart Farm", "yearly": False, "status": "pending"})
    with ThreadPoolExecutor(4) as x:
        assert sorted(x.map(lambda _: a.paid("p", "", "", T), range(4))) == [False, False, False, True]
    assert a.account("u", T)["renewsAt"] == pay.add_months(T, 1)
    assert a.db.get("payments", "p")["receiptNo"] == "AGR-100001"


def test_a_saved_profile_keeps_the_plan_and_the_device():
    c, f = dev(), {"X-Dev-User": "farmer-1"}
    c.post("/v1/profile", headers=f, json={"name": "New Name", "phone": "0770000000", "district": "Kandy", "landAcres": 3})
    assert c.get("/v1/account", headers=f).json()["plan"] == "Smart Farm"
    row = next(x for x in c.get("/v1/admin/farmers", headers={"X-Dev-User": "admin-1", "X-Dev-Role": "admin"}).json() if x["uid"] == "farmer-1")
    assert (row["name"], row["deviceId"], row["sample"]) == ("New Name", "AGX-2041", True)


def test_the_device_database_learns_the_owner():
    calls = []

    class Http:
        def put(self, url, json, timeout):
            calls.append((url, json))
            return type("R", (), {"raise_for_status": lambda self: None})()
    p = People(new_db(), MemoryFiles(), DeviceOwners("https://db.example/", Http()))
    p.db.put("users", "u", {"uid": "u", "name": "N", "deviceId": "AGX-3001"})
    p.link_device("u", Device(deviceId="AGX-3002", fieldName="F"))
    assert calls == [("https://db.example/devices/AGX-3001/ownerUid.json", None), ("https://db.example/devices/AGX-3002/ownerUid.json", "u")]


def test_photos_in_cloud_storage():
    calls = []

    class Http:
        def answer(self, code, content=b""):
            return type("R", (), {"status_code": code, "content": content, "raise_for_status": lambda self: None})()

        def post(self, url, **k):
            calls.append((url, k["params"]["name"], k["headers"]["Content-Type"]))
            return self.answer(200)

        def get(self, url, **k):
            calls.append(url)
            return self.answer(404)
    f = CloudFiles("bucket", Http())
    f.put("leaves/u/1.jpg", b"x")
    assert f.get("leaves/u/1.jpg") is None
    assert calls == [("https://storage.googleapis.com/upload/storage/v1/b/bucket/o", "leaves/u/1.jpg", "image/jpeg"), "https://storage.googleapis.com/storage/v1/b/bucket/o/leaves%2Fu%2F1.jpg"]
    with pytest.raises(HTTPException):
        NoFiles().put("a", b"")


def test_a_database_that_does_not_answer(monkeypatch):
    class Down:
        def __getattr__(self, name):
            raise ServiceUnavailable("secret details")
    monkeypatch.setattr("app.auth.verify", lambda *_: OK)
    c = TestClient(create_app(Settings({"FIREBASE_PROJECT_ID": "test-project"}), db=Down()), raise_server_exceptions=False)
    assert c.get("/health").status_code == 200
    r = c.get("/v1/account", headers={"Authorization": "Bearer x"})
    assert r.status_code == 503 and "secret" not in r.text


@pytest.mark.parametrize("env", [{"FIREBASE_PROJECT_ID": "p", "STORE": "memory"}, {"DUMMY_AUTH": "true", "STORE": "firestore"}, {"DUMMY_AUTH": "true", "STORE": "x"}])
def test_unsafe_settings_are_refused(env):
    with pytest.raises(RuntimeError):
        Settings(env)


def test_the_callers_address_behind_cloud_run():
    if os.environ.get("FIRESTORE_EMULATOR_HOST"):
        pytest.skip("not about the database")
    from app.admin import Audit
    a = Audit(new_db(), proxy=True)
    request = type("R", (), {"client": None, "headers": {"x-forwarded-for": "1.1.1.1, 9.9.9.9"}})()
    a.write(request, {"uid": "x"}, "a", "b", "c")
    assert a.db.find("auditLog")[0]["ip"] == "9.9.9.9"
