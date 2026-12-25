"""AgriNex API."""
import logging
from datetime import date

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from google.api_core.exceptions import GoogleAPICallError, RetryError
from google.auth.exceptions import GoogleAuthError
from requests import RequestException

from . import admin, bookings, notices, payments, people, scans
from . import schemas as s
from . import weather
from .auth import signed_in
from .config import Settings
from .db import Cloud, Memory
from .files import CloudFiles, MemoryFiles, NoFiles
from .models import load_models
from .owners import DeviceOwners
from .rules import RuleBook, allowed, rotation_plan, rotation_reason


log = logging.getLogger("agrinex")


def create_app(settings: Settings | None = None, db=None, files=None, owners=None) -> FastAPI:
    settings = settings or Settings()
    api = FastAPI(title="AgriNex API", version="1.0.0", description="Crop, fertilizer, watering and rain advice.")
    api.state.settings = settings
    db = db or (Memory() if settings.store == "memory" else Cloud(settings.firebase_project))
    files = files or (MemoryFiles() if settings.dummy_auth else CloudFiles(settings.storage_bucket) if settings.storage_bucket else NoFiles())
    owners = owners or (DeviceOwners(settings.rtdb_url) if settings.rtdb_url and not settings.dummy_auth else None)
    book = RuleBook(db)
    crops, fertilizers, watering = load_models(settings)
    api.add_middleware(
        CORSMiddleware,
        allow_origins=settings.allowed_origins,
        allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?" if settings.dummy_auth else None,
        allow_methods=["GET", "POST"],
        allow_headers=["Authorization", "Content-Type"] + (["X-Dev-User", "X-Dev-Role"] if settings.dummy_auth else []),
    )
    user = [Depends(signed_in)]

    @api.exception_handler(GoogleAPICallError)
    @api.exception_handler(RetryError)
    @api.exception_handler(GoogleAuthError)
    @api.exception_handler(RequestException)
    def google_down(request: Request, error: Exception):
        log.error("Google Cloud did not answer: %s", error)
        return JSONResponse({"detail": "The service is busy. Please try again in a moment."}, 503)

    def rule_for(name: str | None):
        return next((r for r in book.all().values() if r.crop.lower() == (name or "").strip().lower()), None)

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
        rules = book.all()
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

    everyone = people.People(db, files, owners)
    if settings.store == "memory" and settings.seed:
        everyone.seed()
    messages = notices.Notices(db, notices.Fcm(settings.firebase_project) if settings.push else None)
    visits, accounts, audit = bookings.Bookings(db), payments.Accounts(db), admin.Audit(db, proxy=settings.on_cloud_run)
    api.state.people = everyone
    api.include_router(scans.routes(db, files, messages, audit))
    api.include_router(payments.routes(settings, accounts, messages))
    api.include_router(notices.routes(messages))
    api.include_router(people.routes(everyone, visits.taken))
    api.include_router(bookings.routes(visits, everyone, messages))
    api.include_router(admin.routes(everyone, accounts, book, messages, audit))
    return api
