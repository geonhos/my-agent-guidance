import json
import os
import sys
from collections import OrderedDict

DEFAULTS = {"host":"localhost","port":8080,"debug":False}


def load_config(path,env=None):
    f = open(path)
    data = json.loads(f.read())
    f.close()
    cfg = {}
    for k in DEFAULTS:
        cfg[k] = DEFAULTS[k]
    for k in data:
        cfg[k] = data[k]
    if env != None:
        if "APP_HOST" in env:
            cfg["host"] = env["APP_HOST"]
        if "APP_PORT" in env: cfg["port"] = int(env["APP_PORT"])
    return cfg
