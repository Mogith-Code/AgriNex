"""tool/firebase_people.py. Uses the Firebase Auth emulator when it is running, else a small stand-in."""
import os
import sys
from pathlib import Path
from uuid import uuid4

import pytest
from app.db import Cloud, Memory

sys.path.insert(0, str(Path(__file__).parents[2] / "tool"))
import firebase_people as fp  # noqa: E402


class Fake(fp.Accounts):
    def __init__(self):
        self.users = {}

    def call(self, what, body):
        if what == ":lookup":
            (key, [value]), = body.items()
            return {"users": [u for u in self.users.values() if u.get(key) == value]}
        if what == ":delete":
            del self.users[body["localId"]]
        else:
            self.users.setdefault(body.get("localId") or uuid4().hex, {}).update(body)
        return {}


@pytest.fixture
def firebase():
    if os.environ.get("FIREBASE_AUTH_EMULATOR_HOST"):
        project = f"demo-{uuid4().hex[:12]}"
        return Cloud(project), fp.Accounts(project)
    return Memory(), Fake()


def test_seed_twice_and_remove(firebase):
    db, accounts = firebase
    for _ in range(2):
        assert fp.seed(db, accounts, "green2026") == 7
    assert len(db.find("users")) == 3 and all(p["sample"] for p in db.find("users") + db.find("officers"))
    assert accounts.find(email=["officer-1@agrinex.example"])["localId"] == "officer-1"
    assert db.find("admins") == []
    assert fp.remove(db, accounts) == 7
    assert db.find("users") == db.find("officers") == [] and accounts.find(localId=["officer-1"]) is None


def test_sample_people_do_not_go_into_a_real_project(firebase):
    db, accounts = firebase
    db.put("users", "real", {"uid": "real", "name": "R", "sample": False})
    with pytest.raises(SystemExit):
        fp.seed(db, accounts, "green2026")
    fp.remove(db, accounts)
    assert [u["uid"] for u in db.find("users")] == ["real"]


def test_a_used_email_stops_everything(firebase):
    db, accounts = firebase
    accounts.call("", {"localId": "someone", "email": "officer-1@agrinex.example"})
    with pytest.raises(SystemExit):
        fp.seed(db, accounts, "green2026")
    assert db.find("users") == [] and accounts.find(localId=["farmer-1"]) is None


def test_a_short_password_is_refused(firebase):
    db, accounts = firebase
    with pytest.raises(SystemExit):
        fp.seed(db, accounts, "short")
    assert db.find("users") == []


def test_make_an_admin(firebase):
    db, accounts = firebase
    with pytest.raises(SystemExit):
        fp.make_admin(db, accounts, "a@example.com")
    accounts.call("", {"localId": "a1", "email": "a@example.com", "displayName": "Test Admin"})
    assert fp.make_admin(db, accounts, "a@example.com") == "a1"
    assert accounts.find(localId=["a1"])["customAttributes"] == '{"role": "admin"}'
    assert db.get("admins", "a1") == {"name": "Test Admin"}
