import os
import socket

from config_loader import load_config


def address(cfg):
    return cfg["host"]+":"+str(cfg["port"])


def banner( cfg ):
    msg = "serving on "+address(cfg)
    if cfg["debug"] == True:
        msg = msg+" (debug)"
    return msg


def main(path):
    print(banner(load_config(path, os.environ)))
