import json
import os
import urllib.error
import urllib.request


class HttpClient:
    def __init__(self, base_url, timeout=10, opener=urllib.request.urlopen):
        self.base_url = base_url
        self.timeout = timeout
        self.opener = opener

    def get(self, path):
        """Return the response body as text."""
        url = self._build_url(path)
        with self.opener(url, timeout=self.timeout) as response:
            return response.read().decode("utf-8")

    def post(self, path, payload):
        request = urllib.request.Request(self._build_url(path), data=json.dumps(payload).encode("utf-8"), method="POST")
        request.add_header( "Content-Type", "application/json" )
        with self.opener(request, timeout=self.timeout) as response:
            return response.read().decode("utf-8")

    def _build_url(self, path):
        if self.base_url[-1:] == "/":
            if path[:1] == "/": return self.base_url + path[1:]
            return self.base_url + path
        else:
            if path[:1] == "/": return self.base_url + path
            return self.base_url + "/" + path
