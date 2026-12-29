# Drill 6: the table with all bookings is deleted

Somebody deletes the wrong table (`measure/drills/6_table.sh`). The same drill by hand, from written steps: [docs/drill-deleted-table.md](../drill-deleted-table.md).

Runs in the branch `results`: first try `2026-12-29_drills_1`, last try `2026-12-29_drills_6`. With the finished code all six were made 4 times. While it happens, 71 made-up people work and three more visit with real browsers.

| | First try | Last try |
|---|---|---|
| The phone rings after | 48 s | 44 s |
| The board works again after | 2 min 32 s | 2 min 07 s |
| In all rounds with the finished code |  | 2 min 07 s to 2 min 39 s |
| Bookings before and after | 250,483 and 250,483 | 250,489 and 250,489 |
| Rows that were saved later and are listed | 6 | 10 |

**What happened.** The board showed an error at once. The log of the database names the second and the command. A new database was made beside the old one as it was one second before, the numbers were compared, and the website changed over.

**What was slow.** Most of the time goes into copying the backup and reading the changes since then. This grows with the size of the database: 250,000 jobs are small.

**What was improved.** In the trials one phone number was missing after the restore, and nobody was told. It had been saved between the deletion and the change-over. Now the restore lists every row that was saved later, and somebody can enter it again.
