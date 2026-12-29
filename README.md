# Production set-up for a field service platform

How a website that a company depends on every day is tested, released, watched and brought back. The website is the [field service platform](https://github.com/SRIDHARSHINI2030/field-service-platform), with bookings, quotes and invoices for a heating and cooling company with five branches. Here a test system and a live system are made completely from code, and what runs is always what is in this repository.

Self-directed work to a simulated client brief. The company is made up and all data is generated.

## What it does

- **Releases that nobody notices.** A new version goes to 10 of 100 visitors, then to half of them, then to everybody. Also when it changes the tables of the database.
- **Bad versions go back by themselves.** When a version has errors, is slow, does not start or cannot change the tables, everybody is back on the old one within minutes, and Git says so too.
- **Backups that were tried.** Every minute of the last days can be brought back. A run each week brings the newest backup back and compares every row.
- **Somebody is called before the customer calls.** 14 alerts, each with a paragraph that says what to do: [docs/alerts.md](docs/alerts.md).
- **Six failures, caused on purpose and measured**, with what was slow and what was changed: [docs/reports](docs/reports).
- **No stored passwords**, and every part may do only what it needs: [docs/security.md](docs/security.md).

Why it is built like this, and what was wrong at first: [docs/decisions.md](docs/decisions.md).

## Results

Measured on 29 December 2026 on GitHub's free machines (4 processor cores, 16 GB of memory), on which the cluster, the database, the monitoring and the made-up people run together. Nothing here has run on a real cloud. Every number has its run in the branch `results`.

![Two parts of the dashboard during a release: the time for an answer stays the same while the requests move to the new version](docs/pictures/release.png)

| What | Result |
|---|---|
| 17 releases while 71 people work, 7 of them with a change to the tables | 0 of 31,831 requests of the load test failed, 0 of 1,025,510 of real browsers |
| From the change in Git until everybody has the version | 3 min 25 s in the middle, 4 min 02 s at most |
| A version with errors, a slow one, one that does not start, one with a wrong table change | the slowest of 3 rounds: taken back after 122 s, 103 s, 206 s, 87 s |
| Live system from nothing, with 250,000 jobs | 7 min 28 s in the middle of 18 times, 9 min 58 s at most |
| Newest backup brought back and compared | 105 s, 1,680,048 rows, all equal |
| Machine with the main database switched off | saving again after 50 s at most, in 4 rounds |
| Table with all bookings deleted | everything back after 2 min 39 s at most, in 4 rounds |
| 95 of 100 requests on a normal day | within 65 ms |
| Ten times the people | 0% of the requests failed |
| Forbidden things that parts of the system tried | 21 tried, 0 succeeded |

The six failure drills with what was slow at first: [docs/reports](docs/reports).

## Run it

You need a Linux computer with 4 processor cores, 16 GB of memory, Docker, Terraform 1.17, kubectl and jq.

```
systems/make.sh live        makes the live system and waits until the website works
measure/works.sh live       signs in as a dispatcher and looks at the board
systems/delete.sh live      deletes it with everything in it
```

`systems/release.sh` releases a version, `measure/under_load.sh` does the same while people work in the system. The workflow "Release" shows how both are used.

The website is then at http://localhost:8080. The same commands with `test` make the smaller test system at http://localhost:8081.

## What is where

- `systems/`: Terraform. It makes a cluster, installs Argo CD and tells it where this repository is. `test.tfvars` and `live.tfvars` are the only differences.
- `apps/`: what belongs to a system, and in which order it is installed.
- `parts/`: programs by others, each with its exact version and our settings. The packages are kept here, so that a system can be made again when somebody else's server is down.
- `website/`: the website, its database, the changes to the tables and the way in for visitors. The version that should run, and the one before it, stand in `website/live/versions.yaml`.
- `made-up-work/`: fills the empty database with 250,000 made-up jobs.
- `measure/`: scripts that measure, `measure/drills/` with the six failures. `measure/guide.sh` carries out the written steps for a person, so that they are known to work.
- `azure/`: the same system as code for Azure, tested against a stand-in, not run yet.
- `docs/`: decisions, security, what to do when the phone rings, and the reports.

Results of every run are in the branch `results`.

## Limits

- What somebody changes by hand in the cluster is put back. What somebody only adds, in a place where Git says nothing, is not noticed: one more setting on the website, for example. That has to be stopped by the rights people have.
- The way in is plain http, because the systems exist only on one computer and only for the length of a run.
