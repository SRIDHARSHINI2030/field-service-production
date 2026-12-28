// Makes the secrets of the website once, inside the cluster. They are never shown and never leave it.
// This job may create secrets here, but it cannot read or change one.

import { randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";

const token = readFileSync("/var/run/secrets/kubernetes.io/serviceaccount/token", "utf8");
const random = () => randomBytes(24).toString("hex");

const owner = random();

const secrets = {
  website: {
    DATABASE_URL: `postgres://fsp_web:${random()}@database:5432/field_service`,
    STRIPE_WEBHOOK_SECRET: random(),
  },
  // The account that owns the tables. The database program reads the first two, the job that changes tables the third.
  "database-owner": { username: "fsp_admin", password: owner, uri: `postgres://fsp_admin:${owner}@database:5432/field_service` },
  // The password of the made-up staff, for the load test.
  "made-up-work": { DEMO_PASSWORD: random() },
};

for (const [name, stringData] of Object.entries(secrets)) {
  const answer = await fetch("https://kubernetes.default.svc/api/v1/namespaces/website/secrets", {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({ metadata: { name }, stringData }),
  });
  if (answer.status === 409) console.log(`${name} is already there.`);
  else if (answer.ok) console.log(`${name} is made.`);
  else throw new Error(`Kubernetes said ${answer.status} to ${name}`);
}
