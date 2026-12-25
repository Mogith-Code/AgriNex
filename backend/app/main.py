"""AgriNex API."""
from datetime import date

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from . import admin, bookings, notices, payments, people, scans
from . import schemas as s
from . import weather
from .auth import signed_in
from .config import Settings
from .models import load_models
from .rules import allowed, load_rules, rotation_plan, rotation_reason


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or Settings()
    api = FastAPI(title="AgriNex API", version="1.0.0", description="Crop, fertilizer, watering and rain advice.")
    api.state.settings = settings
    book = load_rules()
    crops, fertilizers, watering = load_models(settings)
    api.add_middleware(
        CORSMiddleware,
        allow_origins=settings.allowed_origins,
        allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?" if settings.dummy_auth else None,
        allow_methods=["GET", "POST"],
        allow_headers=["Authorization", "Content-Type"] + (["X-Dev-User", "X-Dev-Role"] if settings.dummy_auth else []),
    )
    user = [Depends(signed_in)]

    def rule_for(name: str | None):
        return next((r for r in list(book.values()) if r.crop.lower() == (name or "").strip().lower()), None)

    def need_rule(name: str):
        rule = rule_for(name)
        if rule is None:
            raise HTTPException(404, f"There are no crop rules for {name} yet.")
        return rule

    @api.get("/health", tags=["System"])
    def health():
        return {"ok": True, "modelSource": settings.model_source}

    @api.post("/v1/recommend/crop", response_model=s.CropAdvice, tags=["Advice"])
    def recommend_crop(body: s.CropRequest, user: dict = Depends(signed_in)):
        """The 3 best crops, the crops to avoid and a 3-season plan."""
        report = body.soilReport
        if body.soilReportId and not report:
            if visits is None:
                raise HTTPException(501, "Saved soil reports are not connected yet. Send the values in soilReport.")
            found = visits.report_for(body.soilReportId, user["uid"])
            if found is None:
                raise HTTPException(404, "This soil report was not found.")
            report = s.SoilReport(**{k: found[k] for k in ("N", "P", "K", "pH", "EC")})
        values = body.readings.model_dump() if body.readings else {}
        if report:
            # The lab's pH is more exact than the field sensor's.
            values |= {"N": report.N, "P": report.P, "K": report.K, "ph": report.pH}
        if values.get("ph") is None and values.get("moisture") is None:
            raise HTTPException(422, "There are no soil readings yet. Check your device or add a soil report.")

        history = [r for r in (rule_for(body.cropBefore), rule_for(body.lastCrop)) if r]
        last = rule_for(body.lastCrop)
        # One copy for the whole answer: an admin may save a rule at the same moment.
        rules = dict(book)
        found = crops.predict(rules, values)
        options = [r for r in rules.values() if allowed(r, history)]
        options.sort(key=lambda r: (-found[r.crop]["score"], not r.legume, r.crop))

        results = []
        for rule in options[:3]:
            f = found[rule.crop]
            reasons = ([rotation_reason(rule, last)] if last else []) + f["reasons"]
            results.append({
                "crop": rule.crop, "score": f["score"], "source": f["source"], "reasons": reasons or [rule.note], "watch": f["watch"],
                "days": rule.days_text, "waterNeed": rule.water_need, "target": rule.target, "tips": rule.tips, "schedule": rule.schedule(),
            })
        return {
            "source": crops.source,
            "basedOn": "soil report" if report else "sensors",
            "results": results,
            "avoid": last.avoidAfter if last else [],
            "avoidReason": f"Same family as {last.crop.lower()}; they share soil diseases." if last else "",
            "plan": rotation_plan(rules, {c: f["score"] for c, f in found.items()}, history, body.season, date.today()),
        }

    @api.post("/v1/recommend/fertilizer", response_model=s.Fertilizer, dependencies=user, tags=["Advice"])
    def recommend_fertilizer(body: s.FertilizerRequest):
        """Doses for one acre."""
        rule = need_rule(body.crop)
        values = body.model_dump()
        values["airTemp"] = values.pop("temperature")
        return {
            "crop": rule.crop, "source": fertilizers.source, "reference": rule.source,
            "note": rule.fertilizerText or "General amounts from the Department of Agriculture. Ask your agriculture officer to adjust them to your soil test.",
            **fertilizers.predict(rule, values),
        }

    @api.post("/v1/watering/advice", response_model=s.Watering, dependencies=user, tags=["Advice"])
    def watering_advice(body: s.WateringRequest):
        """Advice only. The device keeps its own safety rules."""
        rule = need_rule(body.crop)
        needs = watering.predict(rule, body.model_dump())
        low, high = rule.target
        reason = ("No moisture reading. Watering stays paused." if needs is None
                  else f"Soil moisture is {body.moisture:g}%. The target is {low}–{high}%.")
        return {"source": watering.source, "needsWater": needs, "target": rule.target, "reason": reason}

    @api.get("/v1/weather", response_model=s.Weather, dependencies=user, tags=["Weather"])
    def rain(lat: float = Query(ge=-90, le=90), lng: float = Query(ge=-180, le=180)):
        """Rain for the next 7 days."""
        return weather.forecast(lat, lng)

    # The stores below live in memory, only for development. Firestore replaces them.
    dev = settings.dummy_auth
    messages = notices.Notices(notices.Fcm(settings.firebase_project) if settings.push else None) if dev else None
    everyone = people.People(people.SEED if settings.seed else None) if dev else None
    visits = bookings.Bookings() if dev else None
    accounts = payments.Accounts() if dev else None
    audit = admin.Audit(everyone.admins) if dev else None
    if dev:
        for uid, plan in everyone.sample_plans.items():
            accounts.plans[uid] = {"plan": plan, "yearly": False, "renewsAt": payments.add_months(people.now(), 1)}
    api.state.people = everyone
    api.include_router(scans.routes(scans.MemoryStore() if dev else None, messages, audit))
    api.include_router(payments.routes(settings, accounts, messages))
    api.include_router(notices.routes(messages))
    api.include_router(people.routes(everyone, visits.taken if visits else None))
    api.include_router(bookings.routes(visits, everyone, messages))
    api.include_router(admin.routes(everyone, visits, accounts, book, messages, audit))
    return api
