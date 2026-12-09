import logging
import secrets

logger = logging.getLogger(__name__)


class Sessions:
    def __init__(self):
        self.active = {}

    def open(self, username):
        token = secrets.token_hex(16)
        self.active[token] = username
        logger.info("session opened for %r", username)
        return token

    def close(self, token):
        if token in self.active: del self.active[token]
