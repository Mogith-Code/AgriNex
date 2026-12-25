import re
from datetime import datetime, timedelta, timezone
from urllib.parse import urlencode

import pytest
from conftest import dev as backend
from conftest import new_db
from app import payments as pay
from app.config import Settings
from app.main import create_app
from fastapi.testclient import TestClient

KEYS = {"DUMMY_AUTH": "true", "PAYHERE_MERCHANT_ID": "1211149", "PAYHERE_MERCHANT_SECRET": "test-secret", "PUBLIC_URL": "https://api.example.com"}
A, B = {"X-Dev-User": "a"}, {"X-Dev-User": "b"}


@pytest.fixture
def c():
    return backend(**KEYS)


@pytest.fixture
def dev():
    return backend()


def start(c, plan="Smart Farm", who=A, **more):
    return c.post("/v1/payments", json={"plan": plan, **more}, headers=who).json()


def notify(c, payment, code="2", sign_with="test-secret", **change):
    form = {"merchant_id": "1211149", "order_id": payment["id"], "payment_id": "320025", "payhere_amount": f"{payment['amount']:.2f}", "payhere_currency": "LKR",
            "status_code": code, "method": "VISA", "card_no": "************4564", **change}
    form["md5sig"] = change.get("md5sig") or pay.notify_signature(form, sign_with)
    return c.post("/v1/payments/payhere/notify", content=urlencode(form), headers={"Content-Type": "application/x-www-form-urlencoded"})


def test_signature_matches_the_formula_of_payhere():
    from hashlib import md5
    up = lambda t: md5(t.encode()).hexdigest().upper()  # noqa: E731
    form = {"merchant_id": "1", "order_id": "2", "payhere_amount": "150.00", "payhere_currency": "LKR", "status_code": "2"}
    assert pay.notify_signature(form, "s") == up("12150.00LKR2" + up("s"))
    assert pay.checkout_hash("1", "2", "150.00", "LKR", "s") == up("12150.00LKR" + up("s"))


def test_a_paid_plan(c):
    p = start(c)["payment"]
    assert (p["amount"], p["status"]) == (1500, "pending")
    assert c.get("/v1/account", headers=A).json()["plan"] == "Free"
    assert notify(c, p).status_code == 200
    done = c.get(f"/v1/payments/{p['id']}", headers=A).json()
    assert (done["status"], done["method"], done["payhereRef"]) == ("paid", "Card ending 4564", "320025")
    assert done["receiptNo"].startswith("AGR-")
    assert c.get("/v1/account", headers=A).json()["plan"] == "Smart Farm"
    assert c.get("/v1/notifications", headers=A).json()[0]["title"] == "Payment received: LKR 1,500"
    end = c.get("/v1/account", headers=A).json()["renewsAt"]
    assert notify(c, p).status_code == 200  # sent twice
    assert c.get("/v1/account", headers=A).json()["renewsAt"] == end
    assert len(c.get("/v1/notifications", headers=A).json()) == 1


def test_yearly_costs_ten_months(c):
    assert start(c, yearly=True)["payment"]["amount"] == 15000
    assert start(c, "Soil Report", yearly=True)["payment"]["amount"] == 1500


@pytest.mark.parametrize("change", [{"sign_with": "guess"}, {"md5sig": "0" * 32}, {"payhere_amount": "1.00"}, {"payhere_currency": "USD"}, {"merchant_id": "999"}, {"md5sig": "é"}])
def test_a_false_message_changes_nothing(c, change):
    p = start(c)["payment"]
    assert notify(c, p, **change).status_code == 400
    assert c.get("/v1/account", headers=A).json()["plan"] == "Free"


def test_failed_then_paid(c):
    p = start(c)["payment"]
    notify(c, p, "-2")
    assert c.get(f"/v1/payments/{p['id']}", headers=A).json()["status"] == "failed"
    assert c.get("/v1/account", headers=A).json()["plan"] == "Free"
    p = start(c)["payment"]
    notify(c, p, "-1")
    notify(c, p)
    assert c.get("/v1/account", headers=A).json()["plan"] == "Smart Farm"
    notify(c, p, "-2")  # a late message must not undo it
    assert c.get("/v1/account", headers=A).json()["plan"] == "Smart Farm"


def test_money_taken_back_ends_the_plan(c):
    p = start(c)["payment"]
    notify(c, p)
    notify(c, p, "-3")
    assert c.get("/v1/account", headers=A).json()["plan"] == "Free"
    notify(c, p)
    assert c.get("/v1/account", headers=A).json()["plan"] == "Free"


def test_the_app_cannot_set_the_price_or_see_others(c):
    assert c.post("/v1/payments", json={"plan": "Smart Farm", "amount": 1}, headers=A).status_code == 422
    assert c.post("/v1/payments", json={"plan": "Free"}, headers=A).status_code == 422
    p = start(c)["payment"]
    assert c.get(f"/v1/payments/{p['id']}", headers=B).status_code == 404
    assert "token" not in p


def test_checkout_page_goes_to_the_sandbox_and_hides_the_secret(c):
    r = start(c, name='Mo"><script>x</script>')
    assert r["checkoutUrl"].startswith("https://api.example.com/pay/")
    path = r["checkoutUrl"].removeprefix("https://api.example.com")
    html = c.get(path).text
    assert 'action="https://sandbox.payhere.lk/pay/checkout"' in html
    assert "test-secret" not in html and "<script>x" not in html
    assert re.search(r'name="amount" value="1500.00"', html)
    assert pay.checkout_hash("1211149", r["payment"]["id"], "1500.00", "LKR", "test-secret") in html
    assert c.get("/pay/wrong").status_code == 404
    assert c.post("/pay-test").status_code in (404, 405)


def test_the_test_page_works_from_start_to_end(dev):
    r = start(dev, "Soil Report")
    html = dev.get(r["checkoutUrl"].removeprefix("http://testserver")).text
    form = dict(re.findall(r'name="(\w+)" value="([^"]*)"', html))
    assert "This is not PayHere" in dev.post("/pay-test", content=urlencode(form)).text
    assert "Thank you" in dev.post("/pay-test/finish", content=urlencode({**form, "code": "2"})).text
    assert dev.get("/v1/account", headers=A).json()["plan"] == "Soil Report"
    assert dev.post("/v1/plan/cancel", headers=A).json()["plan"] == "Free"
    assert len(dev.get("/v1/payments", headers=A).json()) == 1


def test_plan_time():
    t = datetime(2027, 1, 31, tzinfo=timezone.utc)
    assert pay.add_months(t, 1).date().isoformat() == "2027-02-28"
    assert pay.add_months(t.replace(month=12), 1).date().isoformat() == "2028-01-31"
    s = pay.Accounts(new_db())

    def new(i, plan="Smart Farm"):
        s.db.put("payments", i, {"id": i, "uid": "a", "plan": plan, "yearly": False, "status": "pending"})
        return i
    first = datetime(2026, 10, 19, tzinfo=timezone.utc)
    s.paid(new("1"), "", "", first)
    s.paid(new("2"), "", "", first + timedelta(days=20))  # early: no days are lost
    assert s.account("a", first)["renewsAt"].date().isoformat() == "2026-12-19"
    s.paid(new("3", "Soil Report"), "", "", first + timedelta(days=21))
    assert s.account("a", first)["renewsAt"].date().isoformat() == "2026-12-09"
    assert s.account("a", datetime(2026, 12, 10, tzinfo=timezone.utc))["plan"] == "Free"


def test_settings_need_both_keys():
    with pytest.raises(RuntimeError):
        Settings({"DUMMY_AUTH": "true", "PAYHERE_MERCHANT_ID": "1"})
    with pytest.raises(RuntimeError):
        Settings({**KEYS, "PUBLIC_URL": "http://x"})


def test_payments_need_payhere_keys_with_real_sign_in(locked, monkeypatch):
    from app import auth
    monkeypatch.setattr(auth, "verify", lambda *_: {"sub": "u", "iss": "https://securetoken.google.com/test-project"})
    for path in ("/v1/payments/x", "/v1/account"):
        assert locked.get(path).status_code == 401
        assert locked.get(path, headers={"Authorization": "Bearer x"}).status_code in (200, 404)
    assert locked.post("/v1/payments", headers={"Authorization": "Bearer x"}, json={"plan": "Smart Farm"}).status_code == 501
    assert locked.post("/pay-test").status_code in (404, 405)
