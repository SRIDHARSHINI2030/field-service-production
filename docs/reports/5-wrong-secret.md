# Drill 5: a wrong secret

The password of the database in the secret is replaced by a wrong one (`measure/drills/5_secret.sh`).

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_3`. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| The phone rings after | 66 s | 35 s |
| Failed requests | 0 of 1,286 | 0 of 1,517 |
| Everything is right again after | 112 s | 149 s |

**What happened.** Customers noticed nothing: the running copies keep their open connections. A new copy could not have started any more. Without a call this comes out weeks later, when a machine is lost.

**What was slow.** The call can take up to a minute, because a small job asks only once a minute whether a new copy could start.

**What was improved.** Nothing was changed after the first try. Asking more often would be possible, but nobody is waiting while this fault is there.
