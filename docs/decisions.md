# Decisions

What was chosen, why, and what it costs. Where a first choice turned out to be wrong, that is written down too.

**What runs stands in Git, and nothing else changes it.** Argo CD compares the cluster with this repository every 30 seconds and puts back what is different. A release is a change of one line. So there is a history of who released what, and going back is changing the line back. The price: a change needs up to a minute to arrive.

**Terraform makes the cluster and Argo CD, and stops there.** If it also installed the website, every release would need somebody who runs Terraform with rights over everything.

**The packages of others are kept in this repository.** A system has to be made again when somebody else's server is down. The price is 2 MB, and that new versions have to be fetched on purpose.

**A new version goes to 10, then 50, then 100 of 100 visitors, and Prometheus judges it.** The judge looks at two numbers of the new version: failed requests and the time for an answer. Two bad looks, ten seconds apart, and everybody goes back. A version that nobody visits gets no judgement, so this is worth something only with real visitors. A mistake that answers quickly and politely with a wrong price is not noticed by any judge of this kind. For that there are the tests.

**The scripts of a page come from the version of the page.** Found with real browsers: during a release nine of ten visitors of the new version asked the old one for scripts that it did not have, and the page did nothing. The usual load test does not see that. Now the number of the version stands behind the address of each script, the gateway sends the request to that version, and each image also brings the scripts of the version before, for pages that are still open.

**The gateway closes quiet connections, never the website.** The website did it after 5 seconds, sometimes just when the gateway used the connection again. Then a request failed.

**A rule that is always there needs both versions.** Otherwise the gateway forgets a service a few hundredths of a second before it stops sending visitors to it.

**Only reading is tried a second time.** When a copy of the website dies in the middle of a request, the gateway sends reading requests to another copy. A booking is not sent twice, because nobody knows whether it was saved.

**A move of data takes three releases.** Add the new place and keep both equal, use the new place, remove the old one. Each version works with the tables of the one before and the one after it. `measure/side_by_side.sh` tests that before each release and refuses to leave a step out.

**A restore makes a second database beside the first.** Somebody compares the two, and only then the website changes over. Nothing is overwritten, and the old one can be looked at to see what was saved after the moment to which one goes back. The price is room for two databases.

**Backups cannot be deleted for seven days, by nobody.** Whoever steals the key of the website, or the master key of the store, cannot destroy them. The price: a mistake that fills the store cannot be cleaned up for a week either.

**Whoever decides runs twice, whoever watches stands apart.** In the first drills the program that switches the databases over and the one that sends the alerts stood on the machine that was lost. For five minutes nothing was switched and nobody was called.

**A standby that is catching up does not count.** Normally a booking is saved on both databases before the dispatcher is told so. After the drill with the full disk the standby had much to read, and for five minutes every booking waited for it, while all signs were green. Now the main database goes on alone until the standby is less than 16 MB behind. The price: if the main one is lost in exactly these minutes, what the standby has not read yet comes only from the backup store.

**The database notices within 25 seconds that a program has disappeared.** The usual time is two hours. One of the first twenty systems on GitHub never got ready, because a data job had been killed in the middle of its work and its lock stayed.

**Every alert is asked whether it can call at all.** Two of them looked at a measurement under a wrong name. Such an alert never fails, it is only silent. `measure/alerts_see.py` asks Prometheus for every measurement that an alert or the dashboard uses, each time a system is made.

**Every result is searched for keys before it is published.** Terraform printed the private key of a cluster while deleting it, and the check for passwords found it in the published results. The clusters were gone by then. Now the key is cut out where it is printed, and a second look comes before publishing.

**The image gets the repairs of its Linux when it is built.** The base image is fixed to one exact build, so that nothing changes by surprise. On the first day it already had a known hole for which there was a repair.

**A lost machine is noticed after 20 seconds.** The usual 50 seconds, and then five minutes until its programs are started elsewhere, are too long for people who are waiting on the phone. The price: a machine that is only slow for 20 seconds is given up too.

**The number of copies follows the use of the processor.** Between three and nine. More would need more connections than the database takes.

**Everything runs on GitHub's free machines, not on a real cloud.** The student offer of Azure was refused, and the project may not cost anything. So a machine is a container on one computer here. What this set-up shows about releases, restores and rights is the same on a real cloud. What it cannot show: how fast real machines start, how a real network behaves between zones, and what the bill looks like. The code for Azure is in `azure/`, tested against a stand-in, not run yet.
