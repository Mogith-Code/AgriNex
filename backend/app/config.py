"""All settings come from environment variables (see .env.example)."""
import os
from pathlib import Path

HERE = Path(__file__).parent


class Settings:
    def __init__(self, env=os.environ):
        self.model_source = env.get("MODEL_SOURCE", "rules")  # rules | trained
        self.model_dir = Path(env.get("MODEL_DIR", HERE.parents[1] / "ml" / "models"))
        self.dummy_auth = env.get("DUMMY_AUTH", "false").lower() == "true"
        self.firebase_project = env.get("FIREBASE_PROJECT_ID", "")
        self.allowed_origins = [o for o in env.get("ALLOWED_ORIGINS", "").split(",") if o]
        if self.model_source not in ("rules", "trained"):
            raise RuntimeError("MODEL_SOURCE must be 'rules' or 'trained'")
        # Cloud Run always sets K_SERVICE. The open development door must stay shut there.
        if self.dummy_auth and env.get("K_SERVICE"):
            raise RuntimeError("DUMMY_AUTH cannot be used on Cloud Run")
        if not self.dummy_auth and not self.firebase_project:
            raise RuntimeError("Set FIREBASE_PROJECT_ID, or DUMMY_AUTH=true for development")
