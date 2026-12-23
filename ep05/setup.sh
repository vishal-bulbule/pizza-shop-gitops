#!/usr/bin/env bash
set -euo pipefail

echo "Creating the cluster"
kind create cluster --name argocd-arch

echo "Installing Argo CD v3.6.7"
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/install.yaml

echo "Waiting for Argo CD to be ready"
kubectl wait --for=condition=Available deployment --all -n argocd --timeout=300s
kubectl rollout status statefulset/argocd-application-controller -n argocd --timeout=300s

echo "Creating the pizza-shop Application"
kubectl apply -f "$(dirname "$0")/application.yaml"
