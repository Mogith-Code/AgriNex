"""Turns the files of the Firebase console into settings for the phone app and the admin panel.

    python tool/firebase_defines.py                         reads app/android/app/google-services.json
    python tool/firebase_defines.py --web web-config.txt    also reads the firebaseConfig block of the web app

Writes app/firebase.defines.json (Android), and with --web admin/firebase.defines.json. Then:

    flutter run --dart-define=DUMMY_AUTH=false --dart-define-from-file=firebase.defines.json

These values are not secret, but they belong to one project, so git ignores the two files.
"""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).parents[1]


def android(services: dict, package: str = "lk.agrinex.app") -> dict:
    info = services["project_info"]
    client = next((c for c in services["client"] if c["client_info"]["android_client_info"]["package_name"] == package), None)
    if client is None:
        raise SystemExit(f"This file has no Android app with the ID {package}.")
    # Type 3 is the web client. Google sign-in on Android needs it.
    server = next((o["client_id"] for o in client.get("oauth_client", []) if o.get("client_type") == 3), "")
    if not server:
        print("Warning: no web client ID in this file. Switch on Google sign-in in Firebase, add the SHA-1, and download the file again.")
    return {
        "FIREBASE_API_KEY": client["api_key"][0]["current_key"],
        "FIREBASE_APP_ID": client["client_info"]["mobilesdk_app_id"],
        "FIREBASE_SENDER_ID": info["project_number"],
        "FIREBASE_PROJECT_ID": info["project_id"],
        "GOOGLE_SERVER_CLIENT_ID": server,
    }


def web(text: str) -> dict:
    """The block is JavaScript, not JSON, so each value is read by its name."""
    def value(name: str) -> str:
        m = re.search(rf"""["']?{name}["']?\s*:\s*["']([^"']+)["']""", text)
        if not m:
            raise SystemExit(f"The firebaseConfig block has no {name}.")
        return m[1]
    return {
        "FIREBASE_API_KEY": value("apiKey"),
        "FIREBASE_APP_ID": value("appId"),
        "FIREBASE_SENDER_ID": value("messagingSenderId"),
        "FIREBASE_PROJECT_ID": value("projectId"),
    }


def save(path: Path, values: dict):
    path.write_text(json.dumps(values, indent=2) + "\n", encoding="utf8", newline="\n")
    print("Wrote", path)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--services", type=Path, default=ROOT / "app/android/app/google-services.json")
    p.add_argument("--web", type=Path)
    a = p.parse_args()
    if not a.services.exists():
        raise SystemExit(f"{a.services} is not there. Download it from Project settings in the Firebase console.")
    save(ROOT / "app/firebase.defines.json", android(json.loads(a.services.read_text(encoding="utf8"))))
    if a.web:
        save(ROOT / "admin/firebase.defines.json", web(a.web.read_text(encoding="utf8")))
