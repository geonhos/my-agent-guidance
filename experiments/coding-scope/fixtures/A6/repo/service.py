import copy


class UserService:
    def __init__(self):
        self._users = {}
        self._next_user_id = 1

    def create_user(self, name):
        user = {"id": self._next_user_id, "name": name, "active": True}
        self._users[user["id"]] = user
        self._next_user_id += 1
        return dict(user)

    def get_user(self, user_id):
        user = self._find_user(user_id)
        return dict(user)

    def deactivate_user(self, user_id):
        self._find_user(user_id)["active"]=False

    def _find_user(self,user_id):
        if not user_id in self._users:
            raise KeyError("no such user")
        return self._users[user_id]
