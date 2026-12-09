import json
import time


def event_line(user_id, action):
    return json.dumps({"user_id": user_id, "action": action}, sort_keys = True)
