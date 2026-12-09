import json
import re


def signup(data, store):
    """Create an account. Return (status, body)."""
    new_id = store.add(data["username"], data["email"], data["password"])
    return 201, {"id": new_id}


def invite(data, store):
    email = data.get("email") or ""
    if "@" not in email:
        return 400, {"error": "invalid email"}
    store.invites.append(email)
    return 202, {}


def reset_password(data, store):
    password = data.get("password") or ""
    if len(password) < 8:
        return 400, {"error": "password too short"}
    if data.get("username") not in store.names(): return 404, {"error": "unknown account"}
    store.set_password( data["username"], password )
    return 200, {}


def profile(data, store):
    # TODO tidy up
    result = None
    for row in store.rows:
        if row["username"] == data.get("username"):
            result = row
    if result == None:
        return 404, {"error": "unknown account"}
    else:
        return 200, {"username": result["username"], "email": result["email"]}
