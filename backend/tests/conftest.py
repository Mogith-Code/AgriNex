import os
import sys
from pathlib import Path
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).parents[1]))
from app.config import Settings  # noqa: E402
from app.db import Cloud, Memory  # noqa: E402
from app.files import MemoryFiles  # noqa: E402
from app.main import create_app  # noqa: E402
from app.people import People  # noqa: E402


def new_db():
    """Memory, or an empty database in the Firestore emulator when it is running (tool/test_firebase.mjs)."""
    return Cloud(f"demo-{uuid4().hex[:12]}") if os.environ.get("FIRESTORE_EMULATOR_HOST") else Memory()


def dev(**env):
    """The backend in development mode, with the sample people."""
    db, files = new_db(), MemoryFiles()
    People(db, files).seed()
    return TestClient(create_app(Settings({"DUMMY_AUTH": "true", "SEED": "false", **env}), db=db, files=files))


@pytest.fixture(scope="session")
def api():
    return dev()


@pytest.fixture(scope="session")
def locked():
    """Real sign-in."""
    return TestClient(create_app(Settings({"FIREBASE_PROJECT_ID": "test-project"}), db=new_db(), files=MemoryFiles()))
