"""Writes docs/openapi.json and the Postman collection from the backend code.
Run: backend/.venv/Scripts/python tool/api_docs.py"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).parents[1]
sys.path.insert(0, str(ROOT / "backend"))
from app.config import Settings  # noqa: E402
from app.main import create_app  # noqa: E402

BODIES = {
    "/v1/recommend/crop": {"fieldId": "field-1", "season": "Maha", "lastCrop": "Potato", "readings": {"moisture": 42, "ph": 6.4, "soilTemp": 21, "airTemp": 24, "humidity": 78}, "soilReport": {"N": 18, "P": 24, "K": 110, "pH": 6.4, "EC": 0.8}},
    "/v1/recommend/fertilizer": {"crop": "Beans", "N": 18, "P": 24, "K": 110, "moisture": 42},
    "/v1/watering/advice": {"crop": "Potato", "moisture": 38},
    "/v1/scans": {"photo": "<JPEG as base64>", "disease": "Potato Early Blight", "confidence": 54, "second": "Potato Late Blight", "secondConfidence": 39, "source": "demo", "fieldName": "Field 1"},
    "/v1/scans/{id}/follow-up": {"question": "Can I still harvest?"},
    "/v1/payments": {"plan": "Smart Farm", "yearly": False, "name": "Test Farmer", "phone": "0770000000", "city": "Nuwara Eliya"},
    "/v1/notifications/read": {"ids": ["<notification id>"]},
    "/v1/push-token": {"token": "<phone token from Firebase>", "alerts": ["watering", "soil", "offline", "disease"]},
    "/v1/push-token/remove": {"token": "<phone token from Firebase>", "alerts": []},
    "/v1/profile": {"name": "Test Farmer", "phone": "0770000000", "district": "Nuwara Eliya", "landAcres": 1, "lastCrop": "Potato"},
    "/v1/device": {"deviceId": "AGX-3001", "fieldName": "Field 1"},
    "/v1/officer/apply": {"name": "Test Officer", "phone": "0710000000", "district": "Kandy", "areas": "Kandy, Matale", "qualification": "Diploma in Agriculture", "visitFee": 1500, "certificate": "<JPEG as base64>"},
    "/v1/officer/profile": {"areas": "Kandy, Matale", "visitFee": 1500},
    "/v1/bookings": {"officerUid": "officer-1", "day": "2027-01-05", "time": "9:00 AM", "fieldName": "Field 1", "fieldAcres": 1, "notes": "The gate is on the left."},
    "/v1/officer/bookings/{id}/report": {"N": 18, "P": 24, "K": 110, "pH": 6.4, "EC": 0.8, "testDate": "5 Jan 2027", "notes": "Add compost before planting."},
    "/v1/admin/officers/{uid}/reject": {"reason": "The certificate cannot be read."},
    "/v1/admin/crop-rules": {"crop": "Potato", "family": "Solanaceae", "moisture": [40, 60], "ph": [5.5, 6.6], "avoidAfter": ["Tomato", "Chilli", "Brinjal"], "note": "Follow with a legume.", "fertilizerText": "", "treatmentText": ""},
    "/v1/admin/broadcast": {"title": "Heavy rain expected", "message": "Check your drains today.", "type": "Weather", "target": "district", "value": "Nuwara Eliya"},
    "/v1/admin/scans/{id}/answer": {"disease": "Potato Early Blight", "advice": "Remove the leaves with spots."},
}
QUERY = {"/v1/weather": [{"key": "lat", "value": "6.95"}, {"key": "lng", "value": "80.79"}]}

spec = create_app(Settings({"DUMMY_AUTH": "true"})).openapi()
items = []
for path, methods in spec["paths"].items():
    for method, info in methods.items():
        query = QUERY.get(path, [])
        url = {"raw": "{{baseUrl}}" + path + ("?" + "&".join(f"{q['key']}={q['value']}" for q in query) if query else ""), "host": ["{{baseUrl}}"], "path": path.strip("/").split("/"), "query": query}
        request = {"method": method.upper(), "url": url, "description": info.get("description", "")}
        if path in BODIES and method == "post":
            request |= {"header": [{"key": "Content-Type", "value": "application/json"}], "body": {"mode": "raw", "raw": json.dumps(BODIES[path], indent=2)}}
        items.append({"name": info["summary"], "request": request})
collection = {
    "info": {"name": "AgriNex API", "schema": "https://schema.getpostman.com/json/collection/v2.1.0/collection.json"},
    "auth": {"type": "bearer", "bearer": [{"key": "token", "value": "{{idToken}}", "type": "string"}]},
    "variable": [{"key": "baseUrl", "value": "http://localhost:8000"}, {"key": "idToken", "value": ""}],
    "item": items,
}
for name, data in [("openapi.json", spec), ("agrinex.postman_collection.json", collection)]:
    (ROOT / "docs" / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf8", newline="\n")
    print("Wrote docs/" + name)
