# Drill 3: the disk of the database is full

Somebody brings far too much data into the database, until nothing more fits (`measure/drills/3_disk.sh`). Each disk has 4 GB here, and a reserve of 400 MB that only takes room.

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_6`. With the finished code all six were made 4 times. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| The phone rings after | 71 s | 68 s |
| That was before the disk was full by | 64 s | 43 s |
| In all rounds with the finished code |  | 43 s to 236 s |
| Saving works again after the reserve was deleted, in | 1 s | 22 s |
| Longest time to save something in the minute after the end | not measured | 914 ms |

**What happened.** The call came early enough. Nobody did anything on purpose, so the disk ran full and nothing could be saved. Deleting the reserve gave room at once, and after that the large import was deleted.

**What was slow.** What came after it. When everything looked healthy again, nobody could sign in or save for five minutes. The second database had stopped too and was reading what it had missed, and the main one waited for it with every change. Pages could still be read, so no alert noticed. It only came out because the next drill could not begin.

**What was improved.** The second database counts only after it has caught up. A new alert calls when requests get no answer at all. And this drill goes on for a minute after everything is green, and saves something every second.

**What is still open.** In one round (`2026-12-29_drills_5`) 20 of 179 customers had another phone number at the end than the last one that the website had confirmed. In the same minute 21 changes had ended with an error, because the main database waited for the second one, whose disk was full too. Most likely these changes were saved all the same, and the later number was the right one. That run cannot prove it. The browsers now tell a lost number from one that was saved in spite of an error, and in the next round neither happened.
