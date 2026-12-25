"""Crop rules: how well a field fits a crop, what may follow what, and fertilizer plans."""
import json
import time
from dataclasses import asdict, dataclass
from datetime import date

from .config import HERE

ACRES_PER_HA = 2.471
LOW_NITROGEN = 20  # kg/ha, the same limit as in the app


@dataclass(frozen=True)
class Rule:
    crop: str
    family: str
    legume: bool
    moisture: list
    ph: list
    temp: list | None  # None = not known, then it is not checked
    avoidAfter: list
    days: list | None
    note: str
    tips: str
    compostKgPerHa: float | None
    fertilizerKgPerHa: list
    source: str
    toCheck: list
    # Texts the admin writes in A11.
    fertilizerText: str = ""
    treatmentText: str = ""

    @property
    def target(self):
        return tuple(self.moisture)

    @property
    def water_need(self):
        middle = sum(self.moisture) / 2
        return "Low" if middle < 50 else "Medium" if middle < 60 else "High"

    @property
    def days_text(self):
        if not self.days:
            return None
        low, high = self.days
        return f"{low}–{high} days" if high else f"{low}+ days"

    def schedule(self):
        """Doses for one acre."""
        doses = [("Before planting", "Compost", self.compostKgPerHa)] if self.compostKgPerHa else []
        doses += [(d["when"], d["product"], d["kg"]) for d in self.fertilizerKgPerHa]
        return [{"when": w, "product": p, "kgPerAcre": round(kg / ACRES_PER_HA)} for w, p, kg in doses]


def load_rules(path=HERE / "crop_rules.json") -> dict[str, Rule]:
    return {r["crop"]: Rule(**r) for r in json.loads(path.read_text(encoding="utf8"))}


class RuleBook:
    """The rules in crop_rules.json, with the admin's changes from `cropRules` on top."""
    FRESH = 30  # seconds. Another server's change is seen after this time.

    def __init__(self, db):
        self.db, self.base, self._all, self._at = db, load_rules(), None, 0.0

    def all(self) -> dict[str, Rule]:
        if self._all is None or time.monotonic() - self._at > self.FRESH:
            self._all, self._at = {**self.base, **{r["crop"]: Rule(**r) for r in self.db.find("cropRules")}}, time.monotonic()
        return dict(self._all)

    def save(self, rule: Rule):
        self.db.put("cropRules", rule.crop.lower(), asdict(rule))
        self._all = None


def fit(value, low, high, slack) -> float:
    """100 in the middle of the range, 90 at its edges, 0 at `slack` outside it."""
    middle, half = (low + high) / 2, (high - low) / 2
    away = abs(value - middle)
    if away <= half:
        return 100 - 10 * away / half
    return max(0.0, 90 * (1 - (away - half) / slack))


def _num(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


def match(rule: Rule, values: dict) -> tuple[int, list[str], list[str]]:
    """Score, good points and points to watch. Missing readings are not guessed."""
    parts, good, watch = [], [], []
    checks = [  # value, range, how fast it drops outside, weight, text
        ("ph", rule.ph, 1.5, 3, "soil pH", ""),
        ("moisture", rule.moisture, 40, 2, "soil moisture", "%"),
        ("airTemp", rule.temp, 12, 3, "air temperature", "°C"),
    ]
    for key, limits, slack, weight, name, unit in checks:
        value = values.get(key)
        if value is None or limits is None:
            continue
        low, high = limits
        parts.append((fit(value, low, high, slack), weight))
        if low <= value <= high:
            good.append(f"Suits your {name} {_num(value)}{unit}")
        else:
            watch.append(f"Your {name} is {_num(value)}{unit}. This crop likes {_num(low)}–{_num(high)}{unit}.")
    if values.get("N") is not None:
        low_n = values["N"] < LOW_NITROGEN
        parts.append((60 if low_n and not rule.legume else 100, 2))
        if low_n and rule.legume:
            good.append("Grows well in low nitrogen soil")
        elif low_n:
            watch.append("Your soil nitrogen is low. This crop needs more.")
    if not parts:
        return 0, [], []
    return round(sum(s * w for s, w in parts) / sum(w for _, w in parts)), good, watch


def allowed(rule: Rule, history: list[Rule]) -> bool:
    """Not the same family as a crop of the last 2 seasons."""
    return all(rule.family != past.family for past in history[-2:])


def rotation_reason(rule: Rule, last: Rule | None) -> str:
    if last is None:
        return rule.note
    if rule.legume and not last.legume:
        return f"Adds nitrogen after {last.crop.lower()}"
    if last.legume:
        return f"Uses the nitrogen left by {last.crop.lower()}"
    return f"Different family from {last.crop.lower()}"


def season_names(season: str, count: int, today: date) -> list[str]:
    """Maha is planted from September, Yala from April."""
    if season == "Maha":
        year = today.year - 1 if today.month <= 2 else today.year
    else:
        year = today.year if today.month <= 8 else today.year + 1
    names = []
    for _ in range(count):
        if season == "Maha":
            names.append(f"Maha {year}/{(year + 1) % 100:02d}")
            season, year = "Yala", year + 1
        else:
            names.append(f"Yala {year}")
            season = "Maha"
    return names


def rotation_plan(rules, scores: dict[str, int], history: list[Rule], season: str, today: date) -> list[dict]:
    plan, history = [], list(history)
    for name in season_names(season, 3, today):
        options = [r for r in rules.values() if allowed(r, history)]
        # A legume first when the soil had none lately, then the best match.
        need_legume = history and not any(r.legume for r in history[-2:])
        best = max(options, key=lambda r: (bool(need_legume and r.legume), scores[r.crop]))
        plan.append({"season": name, "crop": best.crop, "reason": rotation_reason(best, history[-1] if history else None), "target": best.target})
        history.append(best)
    return plan
