"""Starts the backend on this computer with sign-in switched off (development only)."""
import os
import subprocess
import sys
from pathlib import Path

backend = Path(__file__).parents[1] / "backend"
python = next((p for p in (backend / ".venv/Scripts/python.exe", backend / ".venv/bin/python") if p.exists()), sys.executable)
env = {"DUMMY_AUTH": "true", **os.environ}
sys.exit(subprocess.call([str(python), "-m", "uvicorn", "app.main:create_app", "--factory", "--host", "127.0.0.1", "--port", "8000"], cwd=backend, env=env))
