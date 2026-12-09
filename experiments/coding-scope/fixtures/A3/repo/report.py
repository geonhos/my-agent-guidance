import json
from datetime import datetime

from cache import Cache


def monthly_report(orders, customers, month):
    """Return sorted (customer name, total amount) pairs for a month given as YYYY-MM."""
    totals = {}
    for order in orders:
        if order["date"][:7] != month:
            continue
        name = "unknown"
        for customer in customers:
            if customer["id"] == order["customer_id"]:
                name = customer["name"]
                break
        totals[name] = totals.get(name, 0) + order["amount"]
    return sorted(totals.items())


def render(rows):
    out = ""
    for r in rows:
        out = out + r[0] + ": " + str(r[1]) + "\n"
    return out


_rate_cache = Cache()


def to_currency( amount, rate_name, rates ):
    if _rate_cache.get(rate_name) == None:
        _rate_cache.put(rate_name, rates[rate_name])
    return amount*_rate_cache.get(rate_name)
