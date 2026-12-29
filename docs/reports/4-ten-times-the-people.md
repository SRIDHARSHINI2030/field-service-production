# Drill 4: ten times the people

639 more people begin to work within a minute, 710 instead of 71 (`measure/drills/4_rush.sh`). They, the website, the database and the monitoring share one computer with 4 cores.

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_3`. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| Failed requests of the 639 | could not be judged | 0 of 13,782 (0%) |
| Most copies of the website | could not be judged | 4 |
| 95 of 100 requests within, before the rush | 11 ms | 47 ms |
| At the worst moment | could not be judged | 2,347 ms |
| In the rest of the rush, from second 100 on | could not be judged | 346 ms |
| As fast as before after | could not be judged | 1 s |

**What happened.** In the first try hardly anybody could sign in, because the database was still waiting after drill 3. In the last one everybody was served. For about half a minute, when the last of the 639 had come, pages took up to two seconds, and somebody was called for it.

**What was slow.** The number of copies did not grow beyond four. Whether more would have helped cannot be said from this run.

**What was improved.** The people of this drill sign in before they are counted, and the drill lasts a minute longer, so that one can see what happens after the new copies have come.
