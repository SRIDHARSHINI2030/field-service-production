# The same system on Azure

**Not run yet.** No account was available for this: Microsoft refused the student account, and this project may not cost anything. The code is formatted, validated and tested against a stand-in for Azure (`terraform test`, six tests). That shows that it says what was decided. It does not show that Azure accepts it, and the first real run will need some corrections.

What it makes, for each system in a group of its own that can be deleted as a whole:

| Part | On GitHub's machines | Here |
|---|---|---|
| Cluster | kind, one computer | Azure Kubernetes Service, three machines in three zones |
| Database | CloudNativePG in the cluster | Azure Database for PostgreSQL 18, with a second one in another zone |
| Backups | SeaweedFS, locked for a week | Done by Azure, any minute of the last 14 days |
| Images | GitHub's image store | Azure Container Registry |
| Sign-in of GitHub | The cluster checks GitHub's signature | Entra checks it, with the numbers of the owner and the repository |
| Password of the database | Made in the cluster | Made by Terraform without writing it down, kept in a Key Vault |
| Alerts for the bill | Not needed | At 50, 80 and 100 % of the budget |

`parts/`, `website/` and `apps/` stay the same, with three differences: the folders `database-operator`, `backup` and `backup-store` are not needed, the gateway gets a public address with a certificate, and the restore is done with Azure's own command, which also makes a new server beside the old one.

## Making it and deleting it

```
terraform -chdir=azure apply -var-file=...    makes one system
azure/left_running.sh                         is anything of this project still on Azure?
azure/delete.sh                               shows what would be deleted
azure/delete.sh yes                           deletes all of it for good, also what Terraform has forgotten
```

The workflow "Azure in the evening" asks the same question every day and fails if anything is left. It needs an identity of its own that may only read, because the one that Terraform makes disappears together with the system. Made once by hand: an app registration without a password, the role Reader on the subscription, and a federated credential for `repo:<owner>/<repository>:ref:refs/heads/main`. Its three numbers go into the variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_SUBSCRIPTION_ID` of the repository. They are no secrets. Until they are there, the job is skipped.

Both commands were tried against a stand-in for the program `az` (`azure/tests/commands.sh`), not against Azure.

## What it costs

Public prices of 28 December 2026, region East US 2, in dollars for a month: 812 for the live system, 58 for a test system that is only there in working hours. Together 869.

Where a company can save: 249 with a booking for one year, 177 with machines of half the size if the measurements allow it, 145 without the second database. The last one is not a good idea here: an hour in which 70 people cannot work costs more than 1,400 dollars.
