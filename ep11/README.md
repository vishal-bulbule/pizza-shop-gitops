# GitHub Actions and Argo CD on GKE

A change to the Pizza Shop goes live like this:

1. You push a change to `ep11/app`.
2. GitHub Actions tests it, builds the image and pushes it to Artifact Registry. No key is stored in GitHub.
3. The workflow writes the new image tag in `ep11/deploy/deployment.yaml` and commits it.
4. Argo CD, inside the GKE cluster, sees the commit and updates the shop.

GitHub Actions never gets access to the cluster.

| Path | What it is |
|---|---|
| `app/` | the shop: static pages, a menu file, a Dockerfile and two tests |
| `finished/` | the files we write in the video, to compare with yours |
| `setup.sh` | the Google Cloud steps of the video as commands |
| `cleanup.sh` | shows, and with `--delete` removes, everything this lesson created in Google Cloud |

## What you need

- A Google Cloud project with billing, where you may create clusters, service accounts and identity pools
- `git`, `gcloud`, `kubectl` and `gke-gcloud-auth-plugin`
- Your own fork of this repo, with the Actions tab turned on (GitHub turns workflows off in new forks)

## Change these for your own copy

| Value in the files | Yours |
|---|---|
| `tt-labs-02` | your project ID |
| `109722548550` | your project number: `gcloud projects describe PROJECT_ID` |
| `vishal-bulbule` | your GitHub user name |
| `1508097559` | your fork's ID: the `id` field on `https://api.github.com/repos/YOUR_NAME/pizza-shop-gitops` |

## Files you create

| Create | Compare with |
|---|---|
| `ep11/deploy/deployment.yaml`, `ep11/deploy/service.yaml` | `finished/deploy/` |
| `ep11/argocd/application.yaml` | `finished/argocd/` |
| `.github/workflows/ep11-pizza-ci.yaml` | `finished/workflows/` |

## Install Argo CD

```bash
gcloud container clusters get-credentials pizza-cluster --region us-central1
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
```

## Clean up

Remove the workflow first, so it cannot run against an identity pool that is gone.

```bash
git rm -r .github/workflows/ep11-pizza-ci.yaml ep11/deploy ep11/argocd
git commit -m "pizza: clean up" && git push
PROJECT_ID=your-project bash ep11/cleanup.sh --delete
```

A deleted identity pool keeps its name for 30 days. To run the lesson again sooner, choose another pool name.
