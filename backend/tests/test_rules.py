from datetime import date

import pytest
from app.rules import allowed, fit, load_rules, match, rotation_plan, season_names

R = load_rules()


def test_every_rule_is_complete():
    assert len(R) == 8
    for r in R.values():
        for low, high in (r.moisture, r.ph, r.temp):
            assert low < high
        assert r.source.startswith("https://doa.gov.lk/") and r.schedule()


def test_fit():
    assert fit(50, 40, 60, 40) == 100
    assert fit(40, 40, 60, 40) == fit(60, 40, 60, 40) == 90
    assert fit(20, 40, 60, 40) == 45
    assert fit(0, 40, 60, 40) == 0


def test_missing_readings_are_not_guessed():
    score, good, watch = match(R["Maize"], {"ph": 6.4, "moisture": None})
    assert score == 100 and good == ["Suits your soil pH 6.4"] and watch == []
    assert match(R["Maize"], {}) == (0, [], [])


def test_low_nitrogen_helps_legumes():
    values = {"ph": 6.2, "N": 10}
    assert match(R["Beans"], values)[0] > match(R["Cabbage"], values)[0]


@pytest.mark.parametrize("crop", ["Potato", "Tomato"])
def test_same_family_waits_two_seasons(crop):
    potato, maize, beans = R["Potato"], R["Maize"], R["Beans"]
    assert not allowed(R[crop], [potato])
    assert not allowed(R[crop], [potato, beans])
    assert allowed(R[crop], [potato, beans, maize])


def test_season_names():
    assert season_names("Maha", 3, date(2026, 10, 22)) == ["Maha 2026/27", "Yala 2027", "Maha 2027/28"]
    assert season_names("Maha", 1, date(2027, 1, 5)) == ["Maha 2026/27"]
    assert season_names("Yala", 2, date(2026, 10, 1)) == ["Yala 2027", "Maha 2027/28"]
    assert season_names("Maha", 1, date(2099, 10, 1)) == ["Maha 2099/00"]


@pytest.mark.parametrize("last", list(R))
def test_plan_never_repeats_a_family_too_soon(last):
    scores = {c: 50 for c in R}
    plan = rotation_plan(R, scores, [R[last]], "Maha", date(2026, 10, 22))
    families = [R[last].family] + [R[p["crop"]].family for p in plan]
    for i in range(1, len(families)):
        assert families[i] not in families[max(0, i - 2):i]


def test_doses_are_per_acre():
    doses = {(d["when"], d["product"]): d["kgPerAcre"] for d in R["Green gram"].schedule()}
    assert doses[("Before planting", "TSP")] == 40  # 100 kg/ha
