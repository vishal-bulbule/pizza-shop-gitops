# GitHub Actions and Argo CD on AWS EKS

A change to the Pizza Shop goes live like this:

1. You push a change to `ep10/app`.
2. GitHub Actions tests it, builds the image and pushes it to Amazon ECR. No AWS key is stored in GitHub.
3. The workflow writes the new image tag in `ep10/deploy/deployment.yaml` and commits it.
4. Argo CD, inside the EKS cluster, sees the commit and updates the shop.

GitHub Actions never gets access to the cluster.

| Path | What it is |
|---|---|
| `app/` | the shop: static pages, a menu file, a Dockerfile and two tests |
| `finished/` | the files we write in the video, to compare with yours |
| `setup.sh` | the AWS steps of the video as commands |
| `cleanup.sh` | shows, and with `--delete` removes, everything this lesson created in AWS |

## What you need

- An AWS account where you may create networks, EKS clusters and IAM roles. Sign in as an IAM user or role, not as root
- `python3` to open the shop on your laptop, and `node` if you want to run the test yourself
- `git`, `kubectl` and the AWS CLI, version 2.32 or newer (for `aws login`)
- Your own fork of this repo, with the Actions tab turned on (GitHub turns workflows off in new forks)

## Change these for your own copy

| Value in the files | Yours |
|---|---|
| `992382576275` | your AWS account ID |
| `us-east-1` | your Region |
| `vishal-bulbule` | your GitHub user name |
| `143475073` | your GitHub user ID: `owner.id` on `https://api.github.com/repos/YOUR_NAME/pizza-shop-gitops` |
| `1508097559` | your fork's ID: `id` on the same page |

## "Not authorized to perform sts:AssumeRoleWithWebIdentity"

The subject in the role's trust policy is not the subject GitHub sends. Repos created after 15 July 2026 send names and IDs:

```
repo:OWNER@OWNER_ID/REPO@REPO_ID:ref:refs/heads/main
```

Older repos send only names, unless they were renamed, transferred or switched over:

```
repo:OWNER/REPO:ref:refs/heads/main
```

To see what yours sends, open CloudTrail > Event history, filter by event name `AssumeRoleWithWebIdentity`, and read `userName`.

## Files you create

| Create | Compare with |
|---|---|
| `ep10/deploy/deployment.yaml`, `ep10/deploy/service.yaml` | `finished/deploy/` |
| `ep10/argocd/application.yaml` | `finished/argocd/` |
| `.github/workflows/ep10-pizza-ci.yaml` | `finished/workflows/` |
| the policies of the role `pizza-ci`, in the IAM console | `finished/iam/` |

## Install Argo CD

```bash
aws eks update-kubeconfig --region us-east-1 --name pizza-cluster
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
```

## Clean up

Remove the workflow first, so it cannot run against a role that is gone.

```bash
git pull
git rm -r .github/workflows/ep10-pizza-ci.yaml ep10/deploy ep10/argocd
git commit -m "pizza: clean up" && git push
bash ep10/cleanup.sh --delete
```

The script keeps three things that other projects in your account may use: the GitHub identity provider and the two roles `AmazonEKSAutoClusterRole` and `AmazonEKSAutoNodeRole`. They cost nothing. Add `--shared` to delete them too.
