# Drill 2: a machine is lost

The machine with the main database is switched off, as if somebody had pulled the plug (`measure/drills/2_machine.sh`).

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_6`. With the finished code all six were made 4 times. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| The phone rings after | 30 s | 33 s |
| Work can be saved again after | 43 s | 44 s |
| In all rounds with the finished code |  | 44 s to 50 s |
| Failed requests | 124 of 675 | 108 of 1,138 |
| Saved phone numbers that were missing at the end | 0 | 0 |

**What happened.** Everything that needed the database failed until the second copy had taken over. The website showed its own message and lost nothing that it had confirmed. What else ran on the machine was started on the others.

**What was slow.** In the trials it took more than five minutes. The program that switches the databases, the one that sends the alerts and the backup store all stood on the machine that was lost. Then, on the day of the measurements, a repair from drill 3 broke this drill: the second database counted as ready only while it received changes from the main one. With the main one gone it never did, and it was not allowed to take over. That run was given up after five minutes (`2026-12-29_drills_2`).

**What was improved.** Whoever decides runs twice on two machines, whoever watches stands apart, and a lost machine is noticed after 20 seconds. The second database now has to catch up only when it starts. The lesson is the last one: after each repair all drills are done again, not only the one it was made for.
