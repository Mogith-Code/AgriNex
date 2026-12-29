"""Checks the Firebase sign-in token on every request."""
from fastapi import Depends, HTTPException, Request
from google.auth import exceptions
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

_google = google_requests.Request()


def verify(token: str, project: str) -> dict:
    return id_token.verify_firebase_token(token, _google, audience=project)


def signed_in(request: Request) -> dict:
    """The user's id, role and phone. They come from the token, never from the request body."""
    user = _who(request)
    people = getattr(request.app.state, "people", None)
    if people and people.suspended(user["uid"]):
        raise HTTPException(403, "Your account is paused. Please contact AgriNex.", headers={"X-Account": "suspended"})
    return user


def _who(request: Request) -> dict:
    settings = request.app.state.settings
    if settings.dummy_auth:
        # Development only: the caller may say who it is.
        role = request.headers.get("x-dev-role", "farmer")
        return {"uid": request.headers.get("x-dev-user", "dev-user")[:40], "role": role if role in ("farmer", "officer", "admin") else "farmer"}
    kind, _, token = request.headers.get("authorization", "").partition(" ")
    if kind.lower() != "bearer" or not token:
        raise HTTPException(401, "Please sign in.")
    try:
        claims = verify(token, settings.firebase_project)
    except exceptions.TransportError:
        raise HTTPException(503, "Sign-in could not be checked. Please try again.")
    except (ValueError, exceptions.GoogleAuthError):
        raise HTTPException(401, "Please sign in again.")
    if not claims or claims.get("iss") != f"https://securetoken.google.com/{settings.firebase_project}" or not claims.get("sub"):
        raise HTTPException(401, "Please sign in again.")
    return {"uid": claims["sub"], "role": claims.get("role", "farmer"), "phone": claims.get("phone_number", ""), "name": claims.get("name") or claims.get("email", "")}


def admin(user: dict = Depends(signed_in)) -> dict:
    if user["role"] != "admin":
        raise HTTPException(403, "Only an admin can do this.")
    return user
