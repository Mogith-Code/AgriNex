import base64

import pytest
from conftest import dev
from app.config import Settings
from app.main import create_app
from fastapi.testclient import TestClient

ADMIN = {"X-Dev-User": "admin-1", "X-Dev-Role": "admin"}
F, F2, NEW = {"X-Dev-User": "farmer-1"}, {"X-Dev-User": "sample-asvinitha"}, {"X-Dev-User": "new"}
JPEG = b"\xff\xd8\xff\xe0" + b"paper" * 10
RULE = {"crop": "Potato", "family": "Solanaceae", "moisture": [40, 60], "ph": [5.5, 6.6], "avoidAfter": ["Tomato"], "note": "Follow with a legume"}


@pytest.fixture
def c():
    return dev()


def actions(c):
    return [(a["admin"], a["action"], a["details"]) for a in c.get("/v1/admin/audit", headers=ADMIN).json()]


@pytest.mark.parametrize("path", ["farmers", "officers", "payments", "crop-rules", "alerts", "audit", "officers/sample-chamari/certificate"])
@pytest.mark.parametrize("role", ["farmer", "officer"])
def test_only_an_admin(c, path, role):
    assert c.get(f"/v1/admin/{path}", headers={"X-Dev-User": "admin-1", "X-Dev-Role": role}).status_code == 403


def test_suspend_a_farmer(c):
    f = next(f for f in c.get("/v1/admin/farmers", headers=ADMIN).json() if f["uid"] == "farmer-1")
    assert (f["plan"], f["deviceId"], f["sample"]) == ("Smart Farm", "AGX-2041", True)
    c.post("/v1/admin/farmers/farmer-1/suspend", headers=ADMIN)
    r = c.get("/v1/account", headers=F)
    assert r.status_code == 403 and "paused" in r.json()["detail"]
    assert c.get("/v1/account", headers=F2).status_code == 200
    c.post("/v1/admin/farmers/farmer-1/activate", headers=ADMIN)
    assert c.get("/v1/account", headers=F).status_code == 200
    assert [a[1] for a in actions(c)] == ["Activated farmer", "Suspended farmer"]
    assert c.post("/v1/admin/farmers/nobody/suspend", headers=ADMIN).status_code == 404


def test_approve_and_reject_officers(c):
    a = {"name": "Test", "phone": "0770000001", "district": "Kandy", "areas": "Kandy", "qualification": "Diploma", "visitFee": 1200, "certificate": base64.b64encode(JPEG).decode()}
    c.post("/v1/officer/apply", headers=NEW, json=a)
    assert c.get("/v1/admin/officers/new/certificate", headers=ADMIN).content == JPEG
    assert c.get("/v1/admin/officers/sample-chamari/certificate", headers=ADMIN).status_code == 404
    assert c.post("/v1/admin/officers/new/reject", headers=ADMIN, json={"reason": ""}).status_code == 422
    assert c.post("/v1/admin/officers/new/reject", headers=ADMIN, json={"reason": "Not readable"}).json()["status"] == "rejected"
    assert c.get("/v1/officer/me", headers=NEW).json()["reason"] == "Not readable"
    assert c.post("/v1/officer/apply", headers=NEW, json=a).status_code == 201  # may try again
    assert "new" not in [o["uid"] for o in c.get("/v1/officers", headers=F).json()]
    c.post("/v1/admin/officers/new/approve", headers=ADMIN)
    assert c.post("/v1/admin/officers/new/approve", headers=ADMIN).status_code == 409
    assert "new" in [o["uid"] for o in c.get("/v1/officers", headers=F).json()]
    assert c.get("/v1/officer/bookings", headers=NEW).json() == []
    assert actions(c)[0] == ("Mathujan Vimalaraja", "Approved officer", "Test")


def test_a_crop_rule_changes_the_advice(c):
    ask = {"fieldId": "f", "season": "Maha", "lastCrop": "Potato", "readings": {"moisture": 42, "ph": 6.4, "airTemp": 24}}
    before = [r["crop"] for r in c.post("/v1/recommend/crop", headers=F, json=ask).json()["results"]]
    assert "Beetroot" not in before
    new = {**RULE, "crop": "Beetroot", "family": "Amaranthaceae", "moisture": [32, 52], "ph": [5.8, 7]}
    assert c.post("/v1/admin/crop-rules", headers=ADMIN, json=new).status_code == 200
    first = c.post("/v1/recommend/crop", headers=F, json=ask).json()["results"][0]
    assert first["crop"] == "Beetroot" and first["schedule"] == [] and first["days"] is None
    c.post("/v1/admin/crop-rules", headers=ADMIN, json={**new, "crop": "beetroot", "ph": [8, 9]})
    assert "Beetroot" not in [r["crop"] for r in c.post("/v1/recommend/crop", headers=F, json=ask).json()["results"]]
    assert [a[1:] for a in actions(c)] == [("Updated crop rule", "Beetroot"), ("Added crop rule", "Beetroot")]
    c.post("/v1/admin/crop-rules", headers=ADMIN, json={**RULE, "avoidAfter": ["Tomato", "Capsicum"], "fertilizerText": "Use compost."})
    assert c.post("/v1/recommend/crop", headers=F, json=ask).json()["avoid"] == ["Tomato", "Capsicum"]
    assert c.post("/v1/recommend/fertilizer", headers=F, json={"crop": "Potato", "N": 18, "P": 24, "K": 110}).json()["note"] == "Use compost."


@pytest.mark.parametrize("change", [{"moisture": [60, 40]}, {"moisture": [40, 101]}, {"ph": [2, 6]}, {"ph": [6, 6]}, {"crop": " "}, {"extra": 1}])
def test_wrong_rules(c, change):
    assert c.post("/v1/admin/crop-rules", headers=ADMIN, json={**RULE, **change}).status_code == 422


def test_broadcast(c):
    b = {"title": "Heavy rain", "message": "Check your drains.", "type": "Weather", "target": "plan", "value": "Smart Farm"}
    assert c.post("/v1/admin/broadcast", headers=F, json=b).status_code == 403
    assert c.post("/v1/admin/broadcast", headers=ADMIN, json=b).json()["reached"] == 2
    n = c.get("/v1/notifications", headers=F).json()[0]
    assert (n["type"], n["title"], n["detail"]) == ("alert", "Heavy rain", "Check your drains.")
    assert c.get("/v1/notifications", headers=F2).json() == []
    c.post("/v1/notifications/read", headers=F, json={"ids": [n["id"]]})
    assert c.get("/v1/admin/alerts", headers=ADMIN).json()[0]["opened"] == 1
    assert c.post("/v1/admin/broadcast", headers=ADMIN, json={**b, "target": "district", "value": "Jaffna"}).status_code == 409
    c.post("/v1/admin/farmers/farmer-1/suspend", headers=ADMIN)
    assert c.post("/v1/admin/broadcast", headers=ADMIN, json={**b, "target": "all"}).json()["reached"] == 2


def test_real_sign_in_uses_the_role_and_name_of_the_token(locked, monkeypatch):
    who = {"sub": "u", "role": "admin", "name": "Test Admin", "iss": "https://securetoken.google.com/test-project"}
    monkeypatch.setattr("app.auth.verify", lambda *_: who)
    h = {"Authorization": "Bearer x"}
    assert locked.post("/v1/profile", headers=h, json={"name": "F", "phone": "0770000000", "district": "Kandy", "landAcres": 1}).status_code == 204
    assert [f["name"] for f in locked.get("/v1/admin/farmers", headers=h).json()] == ["F"]
    locked.post("/v1/admin/farmers/u/suspend", headers=h)
    assert locked.get("/v1/admin/farmers", headers=h).status_code == 403


def test_an_email_account_needs_a_real_looking_mobile_number(locked, monkeypatch):
    who = {"sub": "mail-user", "email": "a@example.com", "iss": "https://securetoken.google.com/test-project"}
    monkeypatch.setattr("app.auth.verify", lambda *_: who)
    h, body = {"Authorization": "Bearer x"}, {"name": "F", "district": "Kandy", "landAcres": 2, "lastCrop": "Carrot"}
    assert locked.get("/v1/profile", headers=h).status_code == 404
    for wrong in ("", "0112345678", "77 123", "07712345678"):
        assert locked.post("/v1/profile", headers=h, json={**body, "phone": wrong}).status_code == 422
    for typed in ("77 000 0000", "0770000000", "+94 77 000 0000"):
        assert locked.post("/v1/profile", headers=h, json={**body, "phone": typed}).status_code == 204
        assert locked.get("/v1/profile", headers=h).json()["phone"] == "0770000000"
    # Only an SMS sign-in proves a number, so it wins over the typed one.
    who["phone_number"] = "+94712345678"
    locked.post("/v1/profile", headers=h, json={**body, "phone": "0770000000"})
    me = locked.get("/v1/profile", headers=h).json()
    assert me["phone"].endswith("712345678") and (me["name"], me["landAcres"], me["lastCrop"]) == ("F", 2, "Carrot")
