# Production set-up for a field service platform

How a website that a company depends on every day is tested, released, watched and brought back. The website is the [field service platform](https://github.com/SRIDHARSHINI2030/field-service-platform), with bookings, quotes and invoices for a heating and cooling company with five branches. Here a test system and a live system are made completely from code, and what runs is always what is in this repository.

Self-directed work to a simulated client brief. The company is made up and all data is generated.

## State

Being built. Both systems are made from nothing and deleted again. A new version goes to 10 of 100 visitors, then to half of them, then to everybody, and is taken back by itself when it has errors, is slow, does not start or cannot change the tables. Alerts, backups and the failure drills come next.

Everything runs on the free machines of GitHub, as a cluster of containers on one computer. Nothing here has run on a real cloud.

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
- `measure/`: scripts that measure.

Results of every run are in the branch `results`.

## Limits

- What somebody changes by hand in the cluster is put back. What somebody only adds, in a place where Git says nothing, is not noticed: one more setting on the website, for example. That has to be stopped by the rights people have.
- The way in is plain http, because the systems exist only on one computer and only for the length of a run.
