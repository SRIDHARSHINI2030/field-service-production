"""Writes down for a load test which version has answered, and who had to suffer and when.

    AFFECTED=result.json locust -f .../locustfile.py,measure/affected.py ...

A request counts as affected when it failed or took longer than a second.
"""

import json
import os
import time

from locust import events

SLOW = 1000
seen: dict[str, dict] = {}


@events.request.add_listener
def note(response_time, response=None, exception=None, name="", **_):
    version = getattr(response, "headers", {}).get("x-version", "no answer") if response is not None else "no answer"
    row = seen.setdefault(version, {"requests": 0, "failed": 0, "slow": 0, "affected": [], "what": {}})
    row["requests"] += 1
    row["failed"] += exception is not None
    row["slow"] += response_time > SLOW
    if exception is not None or response_time > SLOW:
        row["affected"].append(time.time())
        row["what"][name] = row["what"].get(name, 0) + 1


@events.quitting.add_listener
def write(**_):
    total = sum(row["requests"] for row in seen.values())
    times = sorted(moment for row in seen.values() for moment in row["affected"])
    result = {
        "requests": total,
        "failed": sum(row["failed"] for row in seen.values()),
        "slower than a second": sum(row["slow"] for row in seen.values()),
        "seconds from the first affected request to the last": round(times[-1] - times[0], 1) if times else 0,
        "first": time.strftime("%H:%M:%S", time.gmtime(times[0])) if times else None,
        "last": time.strftime("%H:%M:%S", time.gmtime(times[-1])) if times else None,
        "by version": {name: {key: row[key] for key in ("requests", "failed", "slow", "what")} for name, row in seen.items()},
    }
    with open(os.environ.get("AFFECTED", "affected.json"), "w") as file:
        json.dump(result, file, indent=2)
