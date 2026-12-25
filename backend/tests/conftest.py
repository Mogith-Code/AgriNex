import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).parents[1]))
from app.config import Settings  # noqa: E402
from app.main import create_app  # noqa: E402


@pytest.fixture(scope="session")
def api():
    return TestClient(create_app(Settings({"DUMMY_AUTH": "true"})))


@pytest.fixture(scope="session")
def locked():
    return TestClient(create_app(Settings({"FIREBASE_PROJECT_ID": "test-project"})))
