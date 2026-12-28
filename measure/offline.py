"""Asks one address ten times a second and writes down when it does not answer.

    python offline.py http://localhost:8080/api/alive result.json

Stops on Ctrl+C or a stop signal and then writes the result.
"""

import json
import signal
import sys
import time
import urllib.error
import urllib.request

address, result = sys.argv[1:3]
gaps: list[dict] = []
asked = failed = 0
going = True


def stop(*_):
    global going
    going = False


signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGINT, stop)

down_since = None
while going:
    start = time.time()
    try:
        with urllib.request.urlopen(address, timeout=2) as answer:
            ok = answer.status == 200
    except (urllib.error.URLError, OSError):
        ok = False
    asked += 1
    failed += not ok
    if not ok and down_since is None:
        down_since = start
    if ok and down_since is not None:
        gaps.append({"from": down_since, "seconds": round(start - down_since, 2)})
        down_since = None
    time.sleep(max(0, 0.1 - (time.time() - start)))

if down_since is not None:
    gaps.append({"from": down_since, "seconds": round(time.time() - down_since, 2), "until": "the end"})
with open(result, "w") as file:
    json.dump({"asked": asked, "failed": failed, "seconds offline": round(sum(gap["seconds"] for gap in gaps), 2), "gaps": gaps}, file, indent=2)
