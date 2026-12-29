"""Does every alert look at measurements that exist? An alert with a wrong name in it never calls, and nobody notices.

    python alerts_see.py live

Takes each measurement out of parts/monitoring/alerts.yaml and the dashboard and asks Prometheus whether it has it. What an
alert is waiting for (an error, a version that was taken back) is left out of the question, because in a healthy system
there is none.
"""

import json
import pathlib
import re
import subprocess
import sys
import urllib.parse

root = pathlib.Path(__file__).resolve().parents[1]
system = sys.argv[1]
WAITED_FOR = r"phase|sync_status|envoy_response_code_class|alertstate|alertname"


def ask(question: str) -> list:
    path = "/api/v1/namespaces/monitoring/services/monitoring-prometheus:9090/proxy/api/v1/query?query=" + urllib.parse.quote(question)
    answer = subprocess.run(["kubectl", "--kubeconfig", root / f"systems/{system}.kubeconfig", "get", "--raw", path],
                            capture_output=True, text=True, check=True).stdout
    return json.loads(answer)["data"]["result"]


text = (root / "parts/monitoring/alerts.yaml").read_text() + (root / "parts/dashboard/website.json").read_text().replace('\\"', '"')
questions = set()
for name, labels in re.findall(r"\b([a-z][a-z0-9_]{6,})\{([^}]+=[^}]+)\}", text):
    parts = [part.strip() for part in re.findall(r'\s*\w+\s*[=!~]+\s*"[^"]*"', labels) if not re.match(rf"\s*({WAITED_FOR})\b", part)]
    # The new version is only there during a release.
    questions.add(f"{name}{{{','.join(parts)}}}".replace("website-new", "website"))
missing = 0
for question in sorted(questions):
    found = bool(ask(f"count({question})"))
    missing += not found
    print("there   " if found else "MISSING ", question)
sys.exit(1 if missing else 0)
