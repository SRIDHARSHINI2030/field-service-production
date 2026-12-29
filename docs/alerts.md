# When the phone rings

One paragraph for each alert, with the same name: what it means, what customers notice, and what to do first. "Now" is called at any hour. "Today" can wait until the morning.

All commands use the file with the sign-in of the system: `export KUBECONFIG=systems/live.kubeconfig`

## RequestsFail (now)

More than 2 of 100 requests to the running version of the website end with an error.

1. Was something released in the last minutes? `git log -3 website/live/versions.yaml`. A new version that fails is taken back by itself. If the error came with a version that everybody has by now, release the one before again: `systems/release.sh live <version before> ...`
2. What do the copies say? `kubectl -n website logs -l app=website --tail=50`
3. Does the database answer? `kubectl -n website get clusters`

## NobodyIsAnswered (now)

The gateway turns away more than half of all visitors itself, because it finds no copy of the website.

1. `kubectl -n website get pods -l app=website`. None there, or none ready?
2. If all are waiting for a machine: `kubectl get nodes`
3. If all start and stop again: `kubectl -n website logs -l app=website --previous`

## RequestsHang (now)

Some requests get no answer, and the gateway gives up after 15 seconds. Often the pages look fine and only saving hangs. Then somebody waits in the database.

1. Who waits, and for what? `systems/psql.sh live "select wait_event_type, wait_event, count(*), max(now() - query_start) from pg_stat_activity where state = 'active' group by 1, 2 order by 3 desc"`
2. "SyncRep": the main database waits for the second copy. Look at that one: `kubectl -n website get pods -l cnpg.io/podRole=instance`. If it cannot be repaired soon, delete its pod, and the main database goes on alone.
3. "Lock": one query holds up the others. `select pid, pg_blocking_pids(pid), left(query, 80) from pg_stat_activity where cardinality(pg_blocking_pids(pid)) > 0`

## PagesAreSlow (now)

5 of 100 requests take longer than a second, for half a minute.

1. Are there more visitors than usual? The number of copies grows by itself, up to a limit. Has it been reached? `kubectl -n website get hpa`
2. Is one query slow? `systems/psql.sh live "select now() - query_start as since, left(query, 80) from pg_stat_activity where state = 'active' order by 1 desc limit 5"`

## CopyOfTheWebsiteMissing (today)

One copy of the website does not work. The others take its visitors. Usually a new one is there within a minute. If not: `kubectl -n website describe pods -l app=website`, the reason is at the end.

## NewCopyCannotStart (now)

Customers notice nothing yet. But if a copy of the website stops now, or a machine is lost, no new one can replace it. Usually a password or key was changed, or the image store does not answer.

1. The reason: `kubectl -n website logs -l app=can-it-start --tail=20`
2. "password authentication failed": the secret `website` and the database do not agree. Run the job that sets the password again: `kubectl -n argocd annotate application website argocd.argoproj.io/refresh=hard`, then sync. If somebody has changed the secret by hand, delete it, and a new one is made.
3. Do not restart the running copies. They are all that works.

## ReleaseTakenBack (today)

A new version had errors, was slow or did not start. Everybody is back on the old one, and Git says so too. Nothing has to be repaired tonight. The reason: `kubectl -n website get rollout website -o jsonpath='{.status.message}'`

## DatabaseGone (now)

No database takes changes. Customers see the website's own message and cannot save anything.

1. `kubectl -n website get clusters` and `kubectl -n website get pods -l cnpg.io/podRole=instance`
2. If the main database is lost, the second copy takes over by itself within about a minute. Wait for that first.
3. If both are gone: restore from the backup, see `docs/drill-deleted-table.md`, from step 6.

## CopyOfTheDatabaseMissing (today)

The database works, but only one copy is left. If this one is lost too, the backup is all there is. A new copy is made by itself as soon as a machine has room for it.

## ChangesAreNotBackedUp (today)

New changes do not reach the backup store, or the nightly copy is missing. Until this is repaired, a lost database means lost work, and the disk of the database fills up slowly.

1. `kubectl -n website get backups --sort-by=.metadata.creationTimestamp | tail -3`
2. `kubectl -n backup-store get pods`
3. `kubectl -n website logs database-a-1 -c plugin-barman-cloud --tail=20`

## DiskFillsUp (now)

Less than 25 % of the disk for the database is free. When it is full, nothing can be saved any more.

0. If it is full already: delete the reserve, a file that only takes room, on the disks of both databases. Then there is time for the rest. `docker exec <machine> rm /var/local-path-provisioner/reserve`. In a real cloud the disk is made larger instead.
1. What takes the room? `kubectl -n website exec database-a-1 -c postgres -- du -sh /var/lib/postgresql/data/pgdata/pg_wal /var/lib/postgresql/data/pgdata/base`
2. If it is `pg_wal`, the backup store has not taken the changes for a while. Look at that first, and the room comes back by itself.
3. If it is `base`, the data has grown, and the disk has to be larger.

## MachineLost (today)

A machine does not answer. What ran there is started on the others after a while. Look whether everything found a place: `kubectl get pods -A | grep -v Running`

## NotAsInGit (today)

Something has not been as in Git for five minutes. With "Unknown", Argo CD cannot compare any more, and then changes by hand are no longer put back. The reason: `kubectl -n argocd get application <name> -o jsonpath='{.status.conditions}'`

## AlertsWork

Comes every five minutes, always. If it stops, nobody watches any more. A real company lets another service, outside of this system, watch for it.
