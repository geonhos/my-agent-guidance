class Store:
    def __init__(self):
        self.rows = []
        self.invites = []

    def add(self, username, email, password):
        self.rows.append({"username": username, "email": email, "password": password})
        return len(self.rows)

    def names(self):
        return [row["username"] for row in self.rows]

    def set_password(self, username, password):
        for row in self.rows:
            if row["username"] == username:
                row["password"] = password
