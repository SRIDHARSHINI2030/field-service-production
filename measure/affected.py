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
    result = {
        "requests": sum(row["requests"] for row in seen.values()),
        "failed": sum(row["failed"] for row in seen.values()),
        "slower than a second": sum(row["slow"] for row in seen.values()),
        "by version": {},
    }
    for name, row in seen.items():
        times = row.pop("affected")
        if times:
            row["first affected"], row["last affected"] = (time.strftime("%H:%M:%S", time.gmtime(moment)) for moment in (times[0], times[-1]))
            row["seconds from the first to the last"] = round(times[-1] - times[0], 1)
        result["by version"][name] = row
    with open(os.environ.get("AFFECTED", "affected.json"), "w") as file:
        json.dump(result, file, indent=2)
