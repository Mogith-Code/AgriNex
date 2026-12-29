"""Puts the sample people into a Firebase project, takes them out, or makes an admin.

    python tool/firebase_people.py seed   --project my-project     sample farmers and officers from seed/demo.json
    python tool/firebase_people.py remove --project my-project     takes the sample people out again
    python tool/firebase_people.py admin  --project my-project --email name@example.com

Run it with the backend's Python after `gcloud auth application-default login`. No key file is needed.
Sample people sign in with <uid>@agrinex.example, e.g. farmer-1@agrinex.example. Nobody can own such an address.
`seed` asks for one password for all of them. It is sent to Firebase and saved nowhere else.
"""
import argparse
import getpass
import json
import os
import sys
from pathlib import Path

import requests

ROOT = Path(__file__).parents[1]
sys.path.insert(0, str(ROOT / "backend"))
from app.db import Cloud  # noqa: E402
from app.people import SEED, People  # noqa: E402


class Accounts:
    """Firebase Authentication (or its emulator)."""

    def __init__(self, project: str):
        host = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST")
        self.url = (f"http://{host}/" if host else "https://") + f"identitytoolkit.googleapis.com/v1/projects/{project}/accounts"
        if host:
            self.http = requests.Session()
            self.http.headers["Authorization"] = "Bearer owner"
        else:
            import google.auth
            from google.auth.transport.requests import AuthorizedSession
            self.http = AuthorizedSession(google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])[0])
            self.http.headers["x-goog-user-project"] = project

    def call(self, what: str, body: dict) -> dict:
        r = self.http.post(self.url + what, json=body, timeout=30)
        if not r.ok:
            raise SystemExit(f"Firebase said no: {r.json().get('error', {}).get('message', r.status_code)}")
        return r.json()

    def find(self, **by) -> dict | None:
        return next(iter(self.call(":lookup", by).get("users", [])), None)

    def role(self, uid: str, role: str):
        self.call(":update", {"localId": uid, "customAttributes": json.dumps({"role": role})})


def sample_email(uid: str) -> str:
    return f"{uid}@agrinex.example"


def seed(db, accounts: Accounts, password: str, path: Path = SEED) -> int:
    if len(password) < 8:
        raise SystemExit("Please use at least 8 characters.")
    real = [f["uid"] for f in db.find("users") if not f.get("sample")] + [o["uid"] for o in db.find("officers") if not o.get("sample")]
    if real:
        raise SystemExit(f"This project already has {len(real)} real people. Sample people do not belong there.")
    data = json.loads(path.read_text(encoding="utf8"))
    people = data["farmers"] + data["officers"]
    for p in people:
        there = accounts.find(email=[sample_email(p["uid"])])
        if there and there["localId"] != p["uid"]:
            raise SystemExit(f"{sample_email(p['uid'])} is used by another account. Nothing was changed.")
    for p in people:
        if not accounts.find(localId=[p["uid"]]):
            accounts.call("", {"localId": p["uid"], "email": sample_email(p["uid"]), "password": password, "displayName": f"{p['name']} (sample)"})
    People(db, None).seed(path)
    # The sample admin has no sign-in. A real admin is made with `admin --email`.
    for uid in data["admins"]:
        db.delete("admins", uid)
    return len(people)


def remove(db, accounts: Accounts) -> int:
    gone = 0
    for col in ("users", "officers"):
        for p in db.find(col, sample=True):
            db.delete(col, p["uid"])
            if accounts.find(localId=[p["uid"]]):
                accounts.call(":delete", {"localId": p["uid"]})
            gone += 1
    return gone


def make_admin(db, accounts: Accounts, email: str) -> str:
    a = accounts.find(email=[email])
    if a is None:
        raise SystemExit("There is no account with this email. Add it first in the Firebase console under Authentication.")
    accounts.role(a["localId"], "admin")
    db.put("admins", a["localId"], {"name": a.get("displayName") or email})
    return a["localId"]


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("what", choices=["seed", "remove", "admin"])
    p.add_argument("--project", required=True)
    p.add_argument("--email")
    a = p.parse_args()
    if a.what == "admin" and not a.email:
        p.error("admin needs --email")
    if input(f"Change the Firebase project '{a.project}'? Type its name again: ").strip() != a.project:
        raise SystemExit("Nothing was changed.")
    db, accounts = Cloud(a.project), Accounts(a.project)
    if a.what == "admin":
        make_admin(db, accounts, a.email)
        print("Done. The admin must sign out and in again.")
    else:
        n = seed(db, accounts, getpass.getpass("Password for the sample people: ")) if a.what == "seed" else remove(db, accounts)
        print(n, "sample people", "added." if a.what == "seed" else "removed.")
