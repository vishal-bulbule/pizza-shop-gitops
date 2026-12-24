# pizza-shop-gitops

Kubernetes manifests for the TechTrapture Pizza Shop. A GitOps agent (Argo CD) reads this repo and keeps the cluster equal to it.

| Folder | Used in | What it deploys |
|---|---|---|
| `ep01/manifests/` | What is GitOps | `storefront-ui` Deployment (2 replicas) and Service, default namespace. `ep01/setup.sh` installs the agent and applies `ep01/application.yaml` |
| `ep02/storefront/` | What is Argo CD | the same `storefront-ui`, deployed by an Argo CD Application into namespace `pizza` |
| `ep03/storefront/` | Argo CD vs Flux | the same storefront for both tools, namespace in Git |
| `ep04/storefront/` | Argo CD install and first app | the same storefront, created from the Argo CD UI (Automatic sync, namespace `pizza`) |
| `ep05/` | How Argo CD works inside | one-command setup (`setup.sh`, `application.yaml`) + the storefront used for the switch-off experiments |
| `ep06/` | Sync policies, waves and hooks | `setup.sh` + `storefront/` for manual, automatic, prune and self-heal; `kitchen/` (Postgres, migration hook, orders-api) for sync waves |
| `ep07/` | Helm chart deployment | one storefront chart (`charts/storefront`) with values per environment (dev/prod), plus a Kustomize base + prod overlay (`kustomize/`); `setup.sh` |
| `ep08/` | Rollback and troubleshooting | `setup.sh` + `storefront/` with a 60 s progress deadline (the release that breaks and is rolled back), `storefront-1/` for the missing-namespace error, `self-overwrite/` breaks on purpose |
| `ep09/` | ApplicationSet vs App of Apps | three environments as folders (`envs/dev`, `staging`, `prod`); `apps/` for App of Apps, `appset/` for the ApplicationSet; `setup.sh` |

To change what runs, change a file here and commit. Do not edit the cluster by hand: the agent puts it back.
