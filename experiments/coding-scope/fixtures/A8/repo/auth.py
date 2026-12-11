import hashlib
import json


def hash_password(p):
    return hashlib.sha256(p.encode("utf-8")).hexdigest()


class AuthService:
    def __init__(self, accounts):
        self.accounts = accounts

    def login(self, username, password):
        if username not in self.accounts:
            return False
        rec = self.accounts[username]
        if rec.get("locked") == True:
            return False
        if rec["password_hash"] != hash_password(password):
            rec["failures"] = rec.get("failures",0)+1
            if rec["failures"]>=5: rec["locked"] = True
            return False
        rec["failures"] = 0
        return True

    def unlock(self, username):
        r = self.accounts[ username ]
        r["locked"] = False
        r["failures"] = 0
