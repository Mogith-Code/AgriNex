"""Runs the backend tests against the Firestore emulator. Used by `npm run backend`."""
import subprocess
import sys
from pathlib import Path

backend = Path(__file__).parents[1] / "backend"
python = next((p for p in (backend / ".venv/Scripts/python.exe", backend / ".venv/bin/python") if p.exists()), sys.executable)
tests = ["store", "bookings", "notices", "payments", "scans", "admin", "seed"]
sys.exit(subprocess.call([str(python), "-m", "pytest", "-q", *(f"tests/test_{t}.py" for t in tests)], cwd=backend))
