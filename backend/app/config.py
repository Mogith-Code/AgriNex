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
        # PayHere: sandbox unless PAYHERE_LIVE=true. The secret stays on the server.
        self.payhere_id = env.get("PAYHERE_MERCHANT_ID", "")
        self.payhere_secret = env.get("PAYHERE_MERCHANT_SECRET", "")
        self.payhere_live = env.get("PAYHERE_LIVE", "false").lower() == "true"
        # PayHere needs an email address. Farmers have none, so receipts go to this one.
        self.payhere_email = env.get("PAYHERE_EMAIL", "receipts@example.com")
        # The address of this service on the internet, for PayHere's answer.
        self.public_url = env.get("PUBLIC_URL", "").rstrip("/")
        # Records: memory with DUMMY_AUTH, else Firestore. The Firestore emulator may be used in development.
        self.store = env.get("STORE", "memory" if self.dummy_auth else "firestore")
        self.storage_bucket = env.get("STORAGE_BUCKET", "")
        self.rtdb_url = env.get("RTDB_URL", "")
        self.on_cloud_run = bool(env.get("K_SERVICE"))
        # Sample farmers and officers from /seed, only in memory.
        self.seed = env.get("SEED", "true").lower() == "true"
        self.push = env.get("PUSH", "false").lower() == "true"
        if self.store not in ("memory", "firestore"):
            raise RuntimeError("STORE must be 'memory' or 'firestore'")
        if self.store == "memory" and not self.dummy_auth:
            raise RuntimeError("Real sign-in needs STORE=firestore, or records would be lost")
        if self.store == "firestore" and self.dummy_auth and not env.get("FIRESTORE_EMULATOR_HOST"):
            raise RuntimeError("DUMMY_AUTH must not open a real database. Use the Firestore emulator.")
        if bool(self.payhere_id) != bool(self.payhere_secret):
            raise RuntimeError("Set both PAYHERE_MERCHANT_ID and PAYHERE_MERCHANT_SECRET")
        if self.payhere_id and not self.public_url.startswith("https://"):
            raise RuntimeError("PayHere needs PUBLIC_URL, starting with https://")
        if self.push and not self.firebase_project:
            raise RuntimeError("PUSH needs FIREBASE_PROJECT_ID")
        if self.model_source not in ("rules", "trained"):
            raise RuntimeError("MODEL_SOURCE must be 'rules' or 'trained'")
        # Cloud Run always sets K_SERVICE. The open development door must stay shut there.
        if self.dummy_auth and env.get("K_SERVICE"):
            raise RuntimeError("DUMMY_AUTH cannot be used on Cloud Run")
        if not self.dummy_auth and not self.firebase_project:
            raise RuntimeError("Set FIREBASE_PROJECT_ID, or DUMMY_AUTH=true for development")
