# Drill 1: a copy of the website stops

One of the copies is killed, without a warning (`measure/drills/1_container.sh`).

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_6`. With the finished code all six were made 4 times. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| All copies work again after | 5 s | 3 s |
| In all rounds with the finished code |  | 3 s to 5 s |
| Failed requests | 0 of 893 | 0 of 864 |

**What happened.** The gateway sent the visitors to the other copies, and Kubernetes started a new one within seconds. Nobody was called, and nobody had to be: the alert for a missing copy waits 30 seconds on purpose.

**What was slow.** Nothing. In the trials on a small computer three requests had failed, because they were on their way to the copy when it died.

**What was improved.** The gateway asks another copy when a reading request is cut off. A booking is not sent twice, because nobody knows whether it was saved.
