import httpx
import pytest
from app import auth, weather
from app.config import Settings

CROP = {"fieldId": "f1", "season": "Maha", "lastCrop": "Potato", "readings": {"moisture": 42, "ph": 6.4, "soilTemp": 21, "airTemp": 24, "humidity": 78}}
REPORT = {"N": 18, "P": 24, "K": 110, "pH": 6.4, "EC": 0.8}


def ask(api, **change):
    return api.post("/v1/recommend/crop", json={**CROP, **change})


def test_crop_advice_from_the_device(api):
    a = ask(api).json()
    assert a["source"] == "rules" and a["basedOn"] == "sensors"
    assert len(a["results"]) == 3 and len(a["plan"]) == 3
    scores = [c["score"] for c in a["results"]]
    assert scores == sorted(scores, reverse=True) and all(0 <= s <= 100 for s in scores)
    assert not {"Potato", "Tomato"} & {c["crop"] for c in a["results"]}
    assert a["avoid"] == ["Tomato", "Chilli", "Brinjal"]
    assert "potato" in a["results"][0]["reasons"][0]


def test_cool_hills_do_not_get_a_hot_weather_crop_first(api):
    a = ask(api, readings={"moisture": 50, "ph": 6.2, "airTemp": 16}).json()
    assert "Green gram" not in [c["crop"] for c in a["results"]]


def test_report_is_used(api):
    a = ask(api, readings=None, soilReport=REPORT).json()
    assert a["basedOn"] == "soil report"
    # The lab pH wins over the sensor.
    b = ask(api, readings={"ph": 9}, soilReport=REPORT).json()
    assert b["results"] == a["results"]


def test_two_seasons_back_counts(api):
    names = {c["crop"] for c in ask(api, lastCrop="Beans", cropBefore="Potato").json()["results"]}
    assert not names & {"Beans", "Green gram", "Potato", "Tomato"}


def test_unknown_last_crop_gives_no_avoid_list(api):
    a = ask(api, lastCrop="Rice").json()
    assert a["avoid"] == [] and len(a["results"]) == 3


@pytest.mark.parametrize("change,code", [
    ({"readings": None}, 422),
    ({"readings": {"humidity": 70}}, 422),
    ({"readings": {"ph": 20}}, 422),
    ({"season": "Summer"}, 422),
    ({"soilReportId": "r1", "readings": None}, 501),
    ({"extra": 1}, 422),
])
def test_bad_requests(api, change, code):
    assert ask(api, **change).status_code == code


def test_fertilizer(api):
    a = api.post("/v1/recommend/fertilizer", json={"crop": "beans", "N": 18}).json()
    assert a["crop"] == "Beans" and a["source"] == "rules"
    assert {"when": "Before planting", "product": "TSP", "kgPerAcre": 109} in a["schedule"]
    assert api.post("/v1/recommend/fertilizer", json={"crop": "Rice"}).status_code == 404


@pytest.mark.parametrize("moisture,needs", [(39, True), (40, False), (61, False), (None, None)])
def test_watering_matches_the_device_rule(api, moisture, needs):
    a = api.post("/v1/watering/advice", json={"crop": "Potato", "moisture": moisture}).json()
    assert a["needsWater"] is needs and a["target"] == [40, 60]


# ---------- Sign-in ----------

@pytest.mark.parametrize("header", [None, "Basic abc", "Bearer ", "Bearer not-a-token"])
def test_needs_a_real_token(locked, header):
    r = locked.post("/v1/recommend/crop", json=CROP, headers={"Authorization": header} if header else {})
    assert r.status_code == 401


def test_token_of_another_project_is_refused(locked, monkeypatch):
    claims = {"sub": "u1", "iss": "https://securetoken.google.com/other"}
    monkeypatch.setattr(auth, "verify", lambda *_: claims)
    go = lambda: locked.post("/v1/recommend/crop", json=CROP, headers={"Authorization": "Bearer x"}).status_code
    assert go() == 401
    claims["iss"] = "https://securetoken.google.com/test-project"
    assert go() == 200


def test_every_v1_route_is_protected(locked):
    for path, item in locked.get("/openapi.json").json()["paths"].items():
        for method in item:
            # PayHere cannot sign in. Its messages are checked by signature (test_payments.py).
            if path.startswith("/v1/") and path != "/v1/payments/payhere/notify":
                assert locked.request(method, path, json={}).status_code == 401, path


def test_open_door_is_refused_on_cloud_run():
    with pytest.raises(RuntimeError):
        Settings({"DUMMY_AUTH": "true", "K_SERVICE": "api"})
    with pytest.raises(RuntimeError):
        Settings({})


# ---------- Weather ----------

def answer(code=200):
    daily = {"time": ["2026-12-25", "2026-12-26"], "precipitation_sum": [3.2, None], "precipitation_probability_max": [80, 10]}
    return httpx.Response(code, json={"daily": daily}, request=httpx.Request("GET", weather.URL))


def test_weather_is_cached_and_hides_the_exact_place():
    weather._cache.clear()
    calls, clock = [], [0]
    def get(url, params, timeout):
        calls.append(params)
        return answer()
    for _ in range(2):
        r = weather.forecast(6.94971, 80.78913, get, lambda: clock[0])
    assert r["totalMm"] == 3.2 and len(calls) == 1
    assert (calls[0]["latitude"], calls[0]["longitude"]) == (6.95, 80.79)
    clock[0] = 4000
    assert weather.forecast(6.94971, 80.78913, lambda *a, **k: answer(500), lambda: clock[0]) == r


def test_weather_down(api, monkeypatch):
    weather._cache.clear()
    monkeypatch.setattr(weather.forecast, "__defaults__", (lambda *a, **k: answer(500), lambda: 0))
    assert api.get("/v1/weather?lat=7&lng=80").status_code == 502
    assert api.get("/v1/weather?lat=700&lng=80").status_code == 422
