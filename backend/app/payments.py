"""Plans and PayHere payments.

1. The app asks for a payment. The price comes from PLANS, never from the app.
2. The app opens /pay/{token}. That page sends the farmer to PayHere.
3. PayHere calls /v1/payments/payhere/notify. Only a correct signature changes a plan.
"""
import calendar
import hashlib
import hmac
import secrets
from datetime import datetime, timedelta, timezone
from html import escape
from typing import Literal
from urllib.parse import parse_qsl

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from .auth import signed_in
from .notices import Notices
from .schemas import In

PLANS = {"Free": 0, "Soil Report": 150, "Smart Farm": 1500, "Farmer Group": 1000}  # LKR a month
PAGE_LIFE = timedelta(minutes=30)
MAX_NOTIFY = 10_000

Status = Literal["pending", "paid", "failed", "cancelled", "refunded"]


def price(plan: str, yearly: bool) -> int:
    """Yearly = 12 months for the price of 10."""
    return PLANS[plan] * (10 if yearly else 1)


def add_months(d: datetime, n: int) -> datetime:
    """31 January + 1 month = 28 or 29 February."""
    y, m = divmod(d.year * 12 + d.month - 1 + n, 12)
    return d.replace(year=y, month=m + 1, day=min(d.day, calendar.monthrange(y, m + 1)[1]))


def _md5(text: str) -> str:
    return hashlib.md5(text.encode()).hexdigest().upper()


def checkout_hash(merchant: str, order: str, amount: str, currency: str, secret: str) -> str:
    return _md5(merchant + order + amount + currency + _md5(secret))


def notify_signature(form: dict, secret: str) -> str:
    return _md5("".join(form.get(k, "") for k in ("merchant_id", "order_id", "payhere_amount", "payhere_currency", "status_code")) + _md5(secret))


class NewPayment(In):
    plan: Literal["Soil Report", "Smart Farm", "Farmer Group"]
    yearly: bool = False
    # PayHere needs a name and phone number for the receipt.
    name: str = Field("", max_length=60)
    phone: str = Field("", max_length=20)
    city: str = Field("", max_length=40)


class Payment(BaseModel):
    id: str
    plan: str
    yearly: bool
    amount: int
    status: Status
    createdAt: datetime
    paidAt: datetime | None = None
    receiptNo: str | None = None
    payhereRef: str | None = None
    method: str | None = None
    periodStart: datetime | None = None
    periodEnd: datetime | None = None


class Checkout(BaseModel):
    payment: Payment
    checkoutUrl: str


class Account(BaseModel):
    plan: str
    yearly: bool
    renewsAt: datetime | None


def plan_of(user: dict | None, now: datetime) -> dict:
    """The plan in a `users` record. A plan that is over counts as Free."""
    u = user or {}
    if u.get("planRenewsAt") and u["planRenewsAt"] > now:
        return {"plan": u["plan"], "yearly": u["planYearly"], "renewsAt": u["planRenewsAt"]}
    return {"plan": "Free", "yearly": False, "renewsAt": None}


NO_PLAN = {"plan": "Free", "planYearly": False, "planRenewsAt": None, "planPaymentId": None}


class Accounts:
    """The plan is part of `users/{uid}`. Payments are in `payments`."""

    def __init__(self, db):
        self.db = db

    def account(self, uid: str, now: datetime) -> dict:
        return plan_of(self.db.get("users", uid), now)

    def cancel(self, uid: str):
        self.db.patch("users", uid, NO_PLAN)

    def by_token(self, token: str):
        return next(iter(self.db.find("payments", token=token)), None)

    def paid(self, id: str, ref: str, method: str, now: datetime) -> bool:
        def work(tx):
            p = tx.get("payments", id)
            if p["status"] in ("paid", "refunded"):
                return False  # PayHere may send the same message again
            a, last = plan_of(tx.get("users", p["uid"]), now), (tx.get("system", "receipts") or {"last": 0})["last"]
            # Paying early for the same plan adds time after the days that are left.
            start = a["renewsAt"] if a["plan"] == p["plan"] else now
            end = add_months(start, 12 if p["yearly"] else 1)
            tx.put("system", "receipts", {"last": last + 1})
            tx.patch("payments", id, {"status": "paid", "paidAt": now, "payhereRef": ref, "method": method, "periodStart": start, "periodEnd": end, "receiptNo": f"AGR-{100001 + last}"})
            tx.patch("users", p["uid"], {"plan": p["plan"], "planYearly": p["yearly"], "planRenewsAt": end, "planPaymentId": id})
            return True
        return self.db.run(work)

    def refunded(self, id: str):
        def work(tx):
            p = tx.get("payments", id)
            u = tx.get("users", p["uid"]) or {}
            if p["status"] != "paid":
                return
            tx.patch("payments", id, {"status": "refunded"})
            if u.get("planPaymentId") == id:
                tx.patch("users", p["uid"], NO_PLAN)
        self.db.run(work)

    def close(self, id: str, status: str, only: tuple):
        """Failed or cancelled. Never changes a payment that is already paid."""
        def work(tx):
            if tx.get("payments", id)["status"] in only:
                tx.patch("payments", id, {"status": status})
        self.db.run(work)


def _page(title: str, body: str, script: str = "") -> HTMLResponse:
    return HTMLResponse(f"""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{escape(title)}</title>
<style>body{{font:17px/1.4 Inter,system-ui,sans-serif;background:#F6FAF4;color:#16402A;max-width:420px;margin:15vh auto;padding:0 20px;text-align:center}}
button{{font:inherit;font-weight:600;width:100%;padding:15px;margin-top:12px;border:0;border-radius:14px;background:#16402A;color:#fff}}.two{{background:#E3EFDD;color:#16402A}}</style>
<h1>{escape(title)}</h1>{body}{script}</html>""", headers={"Cache-Control": "no-store", "Referrer-Policy": "strict-origin-when-cross-origin"})


def _inputs(fields: dict) -> str:
    return "".join(f'<input type="hidden" name="{escape(k)}" value="{escape(str(v))}">' for k, v in fields.items())


def routes(settings, store: Accounts, notices: Notices) -> APIRouter:
    api = APIRouter(tags=["Plans and payments"])
    # Without PayHere keys, development uses its own test page. It never runs with real sign-in.
    test_page = settings.dummy_auth and not settings.payhere_id
    merchant = settings.payhere_id or "TEST"
    secret = settings.payhere_secret or secrets.token_hex(16)

    def now():
        return datetime.now(timezone.utc)

    def ready():
        if not (test_page or settings.payhere_id):
            raise HTTPException(501, "Payments are not connected yet.")
        return store

    def page_payment(token: str) -> dict:
        p = ready().by_token(token)
        if p is None or now() - p["createdAt"] > PAGE_LIFE:
            raise HTTPException(404, "This payment page has ended. Please start again in the app.")
        return p

    @api.get("/v1/account", response_model=Account)
    def account(user: dict = Depends(signed_in)):
        return store.account(user["uid"], now())

    @api.get("/v1/payments", response_model=list[Payment])
    def my_payments(user: dict = Depends(signed_in)):
        """Newest first. Payments that were never finished are left out."""
        return [p for p in store.db.find("payments", newest="createdAt", uid=user["uid"]) if p["status"] not in ("pending", "cancelled")]

    @api.get("/v1/payments/{id}", response_model=Payment)
    def one_payment(id: str, user: dict = Depends(signed_in)):
        p = store.db.get("payments", id)
        if p is None or p["uid"] != user["uid"]:
            raise HTTPException(404, "This payment was not found.")
        return p

    @api.post("/v1/payments", response_model=Checkout, status_code=201)
    def start_payment(body: NewPayment, request: Request, user: dict = Depends(signed_in)):
        db = ready()
        id, token = "AGX" + secrets.token_hex(8).upper(), secrets.token_urlsafe(24)
        p = {**body.model_dump(), "id": id, "token": token, "uid": user["uid"], "amount": price(body.plan, body.yearly), "status": "pending", "createdAt": now()}
        db.db.put("payments", id, p)
        base = settings.public_url or str(request.base_url).rstrip("/")
        return {"payment": p, "checkoutUrl": f"{base}/pay/{token}"}

    @api.post("/v1/plan/cancel", response_model=Account)
    def cancel_plan(user: dict = Depends(signed_in)):
        """Ends the plan now, as F60B says. The farmer returns the device."""
        store.cancel(user["uid"])
        return store.account(user["uid"], now())

    @api.get("/pay/{token}", response_class=HTMLResponse, include_in_schema=False)
    def checkout_page(token: str, request: Request):
        p = page_payment(token)
        if p["status"] == "paid":
            return _page("Already paid", "<p>Go back to the AgriNex app.</p>")
        base = settings.public_url or str(request.base_url).rstrip("/")
        first, _, last = (p["name"].strip() or "AgriNex Farmer").partition(" ")
        amount = f"{p['amount']:.2f}"
        fields = {
            "merchant_id": merchant, "return_url": f"{base}/pay/{token}/back", "cancel_url": f"{base}/pay/{token}/cancel", "notify_url": f"{base}/v1/payments/payhere/notify",
            "order_id": p["id"], "items": f"AgriNex {p['plan']} plan ({'yearly' if p['yearly'] else 'monthly'})", "currency": "LKR", "amount": amount,
            "first_name": first, "last_name": last or first, "email": settings.payhere_email, "phone": p["phone"], "address": p["city"] or "Sri Lanka", "city": p["city"] or "Sri Lanka", "country": "Sri Lanka",
            "hash": checkout_hash(merchant, p["id"], amount, "LKR", secret),
        }
        action = f"{base}/pay-test" if test_page else f"https://{'www' if settings.payhere_live else 'sandbox'}.payhere.lk/pay/checkout"
        return _page("Opening PayHere…", f'<form method="post" action="{escape(action)}">{_inputs(fields)}<button>Continue to PayHere</button></form>', "<script>document.forms[0].submit()</script>")

    @api.get("/pay/{token}/back", response_class=HTMLResponse, include_in_schema=False)
    def back(token: str):
        page_payment(token)
        return _page("Thank you", "<p>Go back to the AgriNex app to see your payment.</p>")

    @api.get("/pay/{token}/cancel", response_class=HTMLResponse, include_in_schema=False)
    def cancelled(token: str):
        p = page_payment(token)
        store.close(p["id"], "cancelled", ("pending",))
        return _page("Payment cancelled", "<p>No money was taken. Go back to the AgriNex app.</p>")

    def handle(form: dict, jobs: BackgroundTasks):
        db = ready()
        if form.get("merchant_id") != merchant or not hmac.compare_digest(notify_signature(form, secret).encode(), form.get("md5sig", "").encode()):
            raise HTTPException(400, "Wrong signature")
        p = db.db.get("payments", form["order_id"])
        if p is None:
            raise HTTPException(404, "Unknown order")
        if form["payhere_currency"] != "LKR" or form["payhere_amount"] != f"{p['amount']:.2f}":
            raise HTTPException(400, "Wrong amount")
        code = form["status_code"]
        if code == "2":
            method = form.get("method", "")[:20]
            card = form.get("card_no", "")[-4:]
            if db.paid(p["id"], form.get("payment_id", "")[:40], f"Card ending {card}" if card.isdigit() and len(card) == 4 else method, now()):
                notices.tell(jobs, p["uid"], "payment", f"Payment received: LKR {p['amount']:,}", p["plan"], f"pay-{p['id']}")
        elif code == "-3":
            db.refunded(p["id"])
        elif code in ("-1", "-2"):
            db.close(p["id"], "cancelled" if code == "-1" else "failed", ("pending", "cancelled"))

    async def form_of(request: Request) -> dict:
        body = await request.body()
        if len(body) > MAX_NOTIFY:
            raise HTTPException(413, "Too large")
        try:
            return dict(parse_qsl(body.decode(), keep_blank_values=True))
        except ValueError:
            raise HTTPException(400, "Not a form")

    @api.post("/v1/payments/payhere/notify", status_code=200)
    async def payhere_notify(request: Request, jobs: BackgroundTasks):
        """Called by PayHere, not by the app. A form with `md5sig`."""
        await run_in_threadpool(handle, await form_of(request), jobs)
        return {"ok": True}

    if test_page:
        @api.post("/pay-test", response_class=HTMLResponse, include_in_schema=False)
        async def fake_payhere(request: Request):
            f = await form_of(request)
            keep = {k: f.get(k, "") for k in ("order_id", "amount", "return_url", "cancel_url")}
            return _page("Test payment", f"""<p>{escape(f.get('items', ''))}<br><b>LKR {escape(keep['amount'])}</b></p><p>This is not PayHere. No money is taken.</p>
<form method="post" action="/pay-test/finish">{_inputs(keep)}<button name="code" value="2">Approve</button><button class="two" name="code" value="-2">Decline</button><button class="two" name="code" value="-1">Cancel</button></form>""")

        @api.post("/pay-test/finish", include_in_schema=False)
        async def fake_finish(request: Request, jobs: BackgroundTasks):
            f = await form_of(request)
            p = await run_in_threadpool(store.db.get, "payments", f.get("order_id", ""))
            if p is None:
                raise HTTPException(404, "Unknown order")
            n = {"merchant_id": merchant, "order_id": p["id"], "payment_id": "TEST-" + secrets.token_hex(4), "payhere_amount": f.get("amount", ""), "payhere_currency": "LKR", "status_code": f.get("code", ""), "method": "TEST"}
            await run_in_threadpool(handle, {**n, "md5sig": notify_signature(n, secret)}, jobs)
            return RedirectResponse(f"/pay/{p['token']}/{'cancel' if f['code'] == '-1' else 'back'}", 303)

    return api
