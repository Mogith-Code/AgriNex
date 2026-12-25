import base64
from datetime import datetime, timedelta

import pytest
from app.bookings import SRI_LANKA, hide_phone
from app.config import Settings
from app.main import create_app
from fastapi.testclient import TestClient

F, F2, O, K = ({"X-Dev-User": u} for u in ("farmer-1", "sample-asvinitha", "officer-1", "sample-kasun"))
REPORT = {"N": 18, "P": 24, "K": 110, "pH": 6.4, "EC": 0.8, "testDate": "19 Oct 2026", "notes": "Add compost"}


@pytest.fixture
def c():
    return TestClient(create_app(Settings({"DUMMY_AUTH": "true"})))


CERTIFICATE = base64.b64encode(b"\xff\xd8\xff\xe0" + b"paper" * 10).decode()


def day(n=3):
    return (datetime.now(SRI_LANKA).date() + timedelta(days=n)).isoformat()


def book(c, who=F, officer="officer-1", **change):
    return c.post("/v1/bookings", headers=who, json={"officerUid": officer, "day": day(), "time": "11:00 AM", "fieldName": "Field 1", "fieldAcres": 1, **change})


def titles(c, who):
    return [n["title"] for n in c.get("/v1/notifications", headers=who).json()]


def test_from_booking_to_crop_advice(c):
    b = book(c).json()
    assert (b["status"], b["visitFee"], b["bookingFee"], b["farmerName"]) == ("requested", 1500, 100, "Mogith Chandrakumar")
    assert titles(c, O) == ["New request: Mogith Chandrakumar"]
    assert c.get("/v1/officer/bookings", headers=O).json()[0]["farmerPhone"] == "+94 77 ••• 4567"
    assert c.post(f"/v1/officer/bookings/{b['id']}/report", headers=O, json=REPORT).status_code == 409  # not accepted yet
    assert c.post(f"/v1/officer/bookings/{b['id']}/accept", headers=O).json()["farmerPhone"] == "0771234567"
    r = c.post(f"/v1/officer/bookings/{b['id']}/report", headers=O, json=REPORT)
    assert r.status_code == 201
    assert c.post(f"/v1/officer/bookings/{b['id']}/report", headers=O, json=REPORT).status_code == 409
    assert titles(c, F) == ["Your soil report is ready", "Renujaan Ravichandran accepted your visit"]
    assert c.get("/v1/reports", headers=F).json()[0]["notes"] == "Add compost"
    assert c.get("/v1/bookings", headers=F).json()[0]["status"] == "done"
    ask = {"fieldId": "f", "season": "Maha", "lastCrop": "Potato", "soilReportId": r.json()["id"]}
    assert c.post("/v1/recommend/crop", headers=F, json=ask).json()["basedOn"] == "soil report"
    assert c.post("/v1/recommend/crop", headers=F2, json=ask).status_code == 404  # not their report


def test_a_time_is_booked_once(c):
    assert book(c).status_code == 201
    assert book(c, F2).status_code == 409
    assert book(c, F2, officer="sample-kasun").status_code == 201
    assert book(c, time="2:00 PM").status_code == 409  # one open visit for a field
    officer = next(o for o in c.get("/v1/officers", headers=F).json() if o["uid"] == "officer-1")
    assert officer["taken"] == [f"{day()} 11:00 AM"]
    assert "phone" not in officer
    id = c.get("/v1/bookings", headers=F).json()[0]["id"]
    assert c.post(f"/v1/bookings/{id}/cancel", headers=F2).status_code == 404
    assert c.post(f"/v1/bookings/{id}/cancel", headers=F).json()["status"] == "cancelled"
    assert book(c, F2).status_code == 201
    assert c.post(f"/v1/officer/bookings/{id}/accept", headers=O).status_code == 409


@pytest.mark.parametrize("change", [{"day": day(0)}, {"day": day(-1)}, {"day": day(60)}, {"time": "3:00 AM"}, {"visitFee": 1}])
def test_wrong_bookings(c, change):
    assert book(c, **change).status_code == 422


def test_only_the_booked_officer(c):
    id = book(c).json()["id"]
    assert c.post(f"/v1/officer/bookings/{id}/accept", headers=K).status_code == 404
    assert c.post(f"/v1/officer/bookings/{id}/accept", headers=F).status_code == 403
    assert c.get("/v1/officer/bookings", headers={**F, "X-Dev-Role": "officer"}).status_code == 403
    assert book(c, F2, officer="sample-chamari").status_code == 404  # not approved
    assert book(c, {"X-Dev-User": "new"}).status_code == 409  # no profile
    c.post(f"/v1/officer/bookings/{id}/decline", headers=O)
    assert titles(c, F) == ["Renujaan Ravichandran cannot visit"]


def test_profile_and_device(c):
    new = {"X-Dev-User": "new"}
    device = {"deviceId": "AGX-3001", "fieldName": "Field 1"}
    assert c.post("/v1/device", headers=new, json=device).status_code == 409
    p = {"name": "Test", "phone": "0770000001", "district": "Kandy", "landAcres": 2}
    assert c.post("/v1/profile", headers=new, json=p).status_code == 204
    assert c.post("/v1/device", headers=new, json={**device, "deviceId": "AGX-2041"}).status_code == 409  # another farmer's
    assert c.post("/v1/device", headers=new, json=device).status_code == 204
    assert c.post("/v1/profile", headers=new, json={**p, "landAcres": 0}).status_code == 422


def test_apply_as_officer(c):
    new = {"X-Dev-User": "new"}
    a = {"name": "Test", "phone": "0770000001", "district": "Kandy", "areas": "Kandy", "qualification": "Diploma", "visitFee": 1200, "certificate": CERTIFICATE}
    assert c.get("/v1/officer/me", headers=new).status_code == 404
    assert c.post("/v1/officer/apply", headers=new, json={**a, "certificate": "bm8="}).status_code == 422
    mine = c.post("/v1/officer/apply", headers=new, json=a).json()
    assert mine["status"] == "pending" and "certificate" not in mine
    assert c.post("/v1/officer/apply", headers=new, json=a).status_code == 409
    assert c.post("/v1/officer/profile", headers=new, json={"areas": "x", "visitFee": 1}).status_code == 403
    assert c.post("/v1/officer/apply", headers=new, json={**a, "status": "active"}).status_code == 422
    assert c.post("/v1/officer/profile", headers=O, json={"areas": "Kandapola", "visitFee": 1700}).json()["visitFee"] == 1700
    assert book(c).json()["visitFee"] == 1700


def test_phone_text():
    assert hide_phone("+94771234567") == "+94 77 ••• 4567"
    assert hide_phone("12") == ""
