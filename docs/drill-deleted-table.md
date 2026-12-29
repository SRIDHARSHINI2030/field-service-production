# Drill 6 by hand: the table with all bookings is gone

For the person who carries it out. You need about 45 minutes, and nothing on your own computer: everything runs in a GitHub Codespace, a computer in the browser. A free GitHub account has 120 processor hours of it each month. This one has 4 processors, so an hour costs 4 of them. At the end you delete it.

Write down the time at each place marked with **Time**. The report in `docs/reports/` needs it.

## 1. Get ready (15 minutes, mostly waiting)

1. On the page of this repository: **Code**, **Codespaces**, the three dots, **New with options**. Choose the machine with 4 cores and 16 GB. **Create codespace**.
2. Wait until the terminal at the bottom shows a line that ends with `$`.
3. Make a branch of your own, which the live system will follow:

```
git switch -c drill && git push -u origin drill
export TF_VAR_revision=drill
```

4. Make the live system. This takes about ten minutes. It is ready when you read `live works after ... seconds`.

```
systems/make.sh live
systems/backup_now.sh live
```

5. Look at the website: tab **Ports**, line 8080, the globe. Show the password and sign in as `dispatcher1.louisville@example.com`. You see the board with the plan of the day. Leave this window open.

```
export KUBECONFIG=$PWD/systems/live.kubeconfig
kubectl -n website get secret made-up-work -o jsonpath='{.data.DEMO_PASSWORD}' | base64 -d; echo
```

## 2. Before it happens

How many bookings are there? Write the number down.

```
systems/psql.sh live 'select count(*) from booking'
```

## 3. It happens

Somebody wanted to clean up and has deleted the wrong table.

```
date -u
systems/psql.sh live 'drop table booking cascade'
```

**Time 1:** the clock that `date -u` has shown.

Go to the window with the board and load it again. What do you see? What would the dispatcher do now? Two sentences for the report.

Go on loading it, about every ten seconds, for one minute. In a real office twenty people would be doing that. Nobody is called because of a single failed page, only when it goes on.

## 4. The phone rings

This command shows the calls. Repeat it until there is one with `"level": "now"`.

```
kubectl -n monitoring exec deploy/phone -- wget -qO- http://127.0.0.1:8080 | jq -c '.[] | select(.level == "now")' | tail -3
```

**Time 2:** what stands behind `"at"`. How many seconds after time 1 is that?

Open `docs/alerts.md` and read the paragraph with the name of the alert.

## 5. What was it, and when?

The website says that something is missing. The database writes down who changes tables:

```
main=$(kubectl -n website get cluster database-a -o jsonpath='{.status.currentPrimary}')
kubectl -n website logs $main -c postgres --since=30m | jq -rc 'select(.record.message? // "" | test("^statement: (drop|alter|truncate)"; "i")) | .record.log_time + "  " + .record.message' | tail -5
```

Find the line with `drop table booking`. **Time 3:** the clock at its beginning. Go back to one second before it.

## 6. Bring it back

Put your time in, one second before the line in the log, and keep the `+00` at the end:

```
systems/restore.sh live make "2027-01-03 10:41:07+00" https://github.com/$GITHUB_REPOSITORY.git drill
```

A new database is made beside the old one. While you wait: why is it not simply put in the place of the old one? One sentence for the report.

**Time 4:** when the command ends. It shows two lines with numbers. Is `booking` there again in the second one, with the number from step 2? It also shows what was saved after the deletion and has to be done again by somebody.

Only if the numbers are right:

```
systems/restore.sh live use https://github.com/$GITHUB_REPOSITORY.git drill
```

**Time 5:** when the board in the other window works again after loading it. It may ask you to sign in once more: a sign-in from the last seconds before the deletion is not in the copy.

## 7. Clean up

```
systems/delete.sh live
git push origin --delete drill
```

Then delete the codespace: on the page of the repository, **Code**, **Codespaces**, the three dots, **Delete**. Otherwise it goes on using your free hours.

## 8. The report

Copy `docs/reports/template.md` to `docs/reports/6-deleted-table-by-hand.md` and fill it in. In your own words: nobody else was there.
