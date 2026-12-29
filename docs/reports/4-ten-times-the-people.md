# Drill 4: ten times the people

639 more people begin to work within a minute, 710 instead of 71 (`measure/drills/4_rush.sh`). They, the website, the database and the monitoring share one computer with 4 cores.

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_6`. With the finished code all six were made 4 times. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| Failed requests of the 639 | could not be judged | 0 of 15,047 (0%) |
| Most copies of the website | could not be judged | 5 |
| 95 of 100 requests within, before the rush | 11 ms | 24 ms |
| At the worst moment | could not be judged | 709 ms |
| In the rest of the rush, from second 100 on | could not be judged | 76 ms |
| As fast as before after | could not be judged | 1 s |

**What happened.** In the first try hardly anybody could sign in, because the database was still waiting after drill 3. With the repaired system everybody was served, in 4 rushes 0 of 57,138 requests failed. The worst moment comes when the last of the 639 have signed in: pages then took up to 709 ms in the best of these rushes and 3,644 ms in the worst. Above two seconds somebody is called.

**What was slow.** The number of copies hardly grew. A new copy is started when each one uses more than 300 thousandths of a core. In the rush it was 198 in the middle, while the whole computer was 99% busy, most of it with the database, the monitoring and the made-up people themselves. More copies would not have helped here. On machines of their own the copies would grow, but that was not measured.

**What was improved.** The people of this drill sign in before they are counted, and the drill lasts a minute longer, so that one can see what happens after the new copies have come.
