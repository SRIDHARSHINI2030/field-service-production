# Drill 3: the disk of the database is full

Somebody brings far too much data into the database, until nothing more fits (`measure/drills/3_disk.sh`). Each disk has 4 GB here, and a reserve of 400 MB that only takes room.

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_3`. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| The phone rings after | 71 s | 113 s |
| That was before the disk was full by | 64 s | 110 s |
| Saving works again after the reserve was deleted, in | 1 s | 3 s |
| Longest time to save something in the minute after the end | not measured | 1,869 ms |

**What happened.** The call came early enough. Nobody did anything on purpose, so the disk ran full and nothing could be saved. Deleting the reserve gave room at once, and after that the large import was deleted.

**What was slow.** What came after it. When everything looked healthy again, nobody could sign in or save for five minutes. The second database had stopped too and was reading what it had missed, and the main one waited for it with every change. Pages could still be read, so no alert noticed. It only came out because the next drill could not begin.

**What was improved.** The second database counts only after it has caught up. A new alert calls when requests get no answer at all. And this drill goes on for a minute after everything is green, and saves something every second.
