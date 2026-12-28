"""tool/firebase_defines.py, with made-up values."""
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parents[2] / "tool"))
import firebase_defines as fd  # noqa: E402


def services(package="lk.agrinex.app"):
    return {
        "project_info": {"project_number": "1", "project_id": "demo-x"},
        "client": [{
            "client_info": {"mobilesdk_app_id": "1:1:android:a", "android_client_info": {"package_name": package}},
            "oauth_client": [{"client_id": "phone", "client_type": 1}, {"client_id": "web", "client_type": 3}],
            "api_key": [{"current_key": "k"}],
        }],
    }


def test_android_file():
    assert fd.android(services()) == {"FIREBASE_API_KEY": "k", "FIREBASE_APP_ID": "1:1:android:a", "FIREBASE_SENDER_ID": "1", "FIREBASE_PROJECT_ID": "demo-x", "GOOGLE_SERVER_CLIENT_ID": "web"}
    with pytest.raises(SystemExit):
        fd.android(services("another.app"))


def test_web_block():
    block = """const firebaseConfig = { apiKey: "k", authDomain: "demo-x.firebaseapp.com", projectId: 'demo-x', messagingSenderId: "1", appId: "1:1:web:a" };"""
    assert fd.web(block) == {"FIREBASE_API_KEY": "k", "FIREBASE_APP_ID": "1:1:web:a", "FIREBASE_SENDER_ID": "1", "FIREBASE_PROJECT_ID": "demo-x"}
    with pytest.raises(SystemExit):
        fd.web("nothing")
