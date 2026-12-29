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

The IAM form "Web identity" writes the line with names only, and it may write it twice. Replace both with the one line you need.

To see what yours sends, open CloudTrail > Event history, filter by event name `AssumeRoleWithWebIdentity`, and read `userName`.

## Files you create

| Create | Compare with |
|---|---|
| `ep10/deploy/deployment.yaml`, `ep10/deploy/service.yaml` | `finished/deploy/` |
| `.github/workflows/ep10-pizza-ci.yaml` | `finished/workflows/` |
| the policies of the role `pizza-ci`, in the IAM console | `finished/iam/` |
| the Application `pizza-shop`, in the Argo CD page (**+ New App**) | `finished/argocd/application.yaml`, the same fields as a file |

Create the workflow last. The commit that adds it starts the first run.

The form is good for learning, but then the Application is not in Git. For a team, keep the file and run `kubectl apply -f ep10/finished/argocd/application.yaml`.

## A release without a gap

Five lines in `deployment.yaml` keep the shop open while a new version starts:

```yaml
spec:
  minReadySeconds: 60        # a new pod must be ready for 60 seconds before an old one may go
...
          lifecycle:
            preStop:
              sleep:
                seconds: 30  # an old pod waits 30 seconds before it stops
```

The load balancer needs time to accept a new pod, and time to stop sending visitors to an old one. Without these lines, both old pods can be gone before the load balancer has accepted the new ones, and visitors see errors for a few seconds.

The 30 seconds count inside the time Kubernetes gives a pod to stop, which is also 30 seconds by default. That is fine for these static pages. If your app needs time to finish its requests, set a higher `terminationGracePeriodSeconds`.

The price: a release takes minutes instead of seconds, and for that time visitors can get the old or the new page.

## Install Argo CD

```bash
aws eks update-kubeconfig --region us-east-1 --name pizza-cluster
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml
```

## Clean up

By hand, in this order:

1. GitHub: delete the workflow first, so it cannot run against a role that is gone. Then the folder `ep10/deploy` and your test branch.
2. Argo CD: delete `pizza-shop` with **Foreground**. Wait until EC2 > Load Balancers is empty.
3. EKS: delete the cluster `pizza-cluster`. Its machine goes with it.
4. ECR: delete the repository `pizza-shop/storefront-ui`.
5. VPC: delete the NAT gateway and wait for **Deleted**. Then release its Elastic IP. Then delete the VPC `pizza-vpc`.
6. IAM: delete the role `pizza-ci`. Delete `AmazonEKSAutoClusterRole`, `AmazonEKSAutoNodeRole` and the GitHub provider only if nothing else uses them.

Then check. This deletes nothing, it only looks:

```bash
bash ep10/cleanup.sh
```

Or let the script do steps 2 to 6, after you have done step 1:

```bash
bash ep10/cleanup.sh --delete
```

The script keeps three things that other projects in your account may use: the GitHub identity provider and the two roles `AmazonEKSAutoClusterRole` and `AmazonEKSAutoNodeRole`. They cost nothing. Add `--shared` to delete them too.
