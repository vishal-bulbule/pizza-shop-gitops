# pizza-shop-gitops

Kubernetes manifests for the TechTrapture Pizza Shop. A GitOps agent (Argo CD) reads this repo and keeps the cluster equal to it.

## Fork this repo (do this first)

The videos push changes to Git, so you need a copy you can write to. My repo is read-only for you: a push to it fails with 403.

1. Click **Fork** (top right on GitHub) and fork this repo to your own account.
2. Clone **your** fork:
   ```bash
   git clone https://github.com/YOUR_GITHUB_USER/pizza-shop-gitops.git
   cd pizza-shop-gitops
   ```
3. Replace my repo URL with yours wherever you see it:
   - `repoURL:` in the `application.yaml` files (`ep01/`, `ep05/`, `ep09/apps/`, `ep09/appset/`), then commit and push;
   - `--repo` in every `argocd app create` / `argocd app set` command, and the repository URL in the Argo CD UI form.

   One command does the files (macOS: use `sed -i ''`):
   ```bash
   grep -rl 'github.com/vishal-bulbule/pizza-shop-gitops.git' . | xargs sed -i 's#github.com/vishal-bulbule/pizza-shop-gitops.git#github.com/YOUR_GITHUB_USER/pizza-shop-gitops.git#g'
   ```
   Leave `ep08/self-overwrite/application.yaml` alone: its `-typo` URL is wrong on purpose.
4. Pushing needs you signed in to GitHub: the browser for web edits, a personal access token or SSH key for `git push`.
   Ep 9 also uses the GitHub CLI: run `gh auth login`, and create the ruleset on your fork (rulesets need admin rights on the repo).

To open the Pizza Shop in a browser, run `kubectl proxy` and go to
`http://localhost:8001/api/v1/namespaces/NAMESPACE/services/storefront-ui:80/proxy/`
(`NAMESPACE` is `default` in Ep 1, `pizza-dev` / `pizza-prod` in Ep 7 and Ep 9, `pizza` in the others).

Ep 4's private-repo step uses a small password-protected Git server on my laptop as a stand-in for a company's private repo. On yours, use a private GitHub repo with a read-only fine-grained token as the password.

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
