# Security

`measure/rights.sh` lets every part of a running system try what it must not be able to do. The workflow "Release" runs it each time.

## Nobody has a password that is worth stealing

- GitHub stores none for this project. A run signs in to the cluster with a statement that GitHub signs for it, good for some minutes. The cluster accepts only one workflow, on one branch, of this one repository (`systems/github/authentication.yaml`).
- The passwords of the database and the keys of the backup store are made inside the cluster. The jobs that make them can create a secret, but they cannot read one. They never appear in Git, in Terraform or in a log.

## Each part may do only what it needs

| Part | May | May not |
|---|---|---|
| Release run of GitHub | Look at a release, write a number into Git | Read secrets, change or delete anything in the cluster |
| Website | Answer the gateway, ask its database | Reach the internet, Kubernetes, the backups or the monitoring, write to its own disk |
| Account of the website in the database | What the person who is signed in may do | See anything without a signed-in person, change tables |
| Key for the backups | Add and read | Delete, end the lock |
| Argo CD | Install everything that belongs to a system | Change its own rights |
| Monitoring and logs | Read numbers and lines | Read secrets, open a shell |

## Gates before a release

| Question | How |
|---|---|
| Are all tests green? | GitHub's record of the tests for exactly this commit |
| Is there a password in the history? | Gitleaks, over the whole history of both repositories |
| Does the image have a known hole for which there is a repair? | Trivy, high and critical |
| Is there an unsafe setting? | Trivy, high and critical |
| Have we built this image ourselves? | Cosign, signed with the identity of the workflow, no key |
| Can the running version live with the new tables? | `measure/side_by_side.sh` |

`measure/bad_changes.sh` tries five changes that are bad on purpose, and each one has to be stopped by its gate.

All programs of others, and all actions of GitHub, are pinned to one exact version. Actions and base images are pinned by their fingerprint.

## What is not covered

- The way in is http. The systems exist only on one computer and only for the length of a run. A real one needs a certificate.
- The signature is checked before a release, not by the cluster itself. Somebody with the right to write to `main` could go round it. In a company this branch needs a second person for each change.
- Argo CD has almost all rights in the cluster, except over its own. Whoever can write to `main` can therefore run anything there.
- The backup store is in the same cluster, on a machine of its own. A real one belongs in another account and another place.
