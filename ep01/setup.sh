#!/usr/bin/env bash
set -euo pipefail

echo "Installing the GitOps agent into the cluster"
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo "Waiting for the agent to be ready"
kubectl wait --for=condition=Available deployment --all -n argocd --timeout=300s
kubectl rollout status statefulset/argocd-application-controller -n argocd --timeout=300s

echo "Pointing the agent at the Git repo, folder ep01/manifests"
kubectl apply -f "$(dirname "$0")/application.yaml"

echo "Done. Watch it with: kubectl get deploy storefront-ui -w"
