#!/usr/bin/env bash
# Deletes everything this lesson created in Google Cloud.
# Usage: PROJECT_ID=your-project bash cleanup.sh            shows what is there
#        PROJECT_ID=your-project bash cleanup.sh --delete   deletes it
set -uo pipefail
PROJECT_ID=${PROJECT_ID:?Set PROJECT_ID to your Google Cloud project}
REGION=${REGION:-us-central1}
CLUSTER=${CLUSTER:-pizza-cluster}
REPO=${REPO:-pizza-shop}
POOL=${POOL:-pizza-github}
ACCOUNT=${ACCOUNT:-pizza-ci}
EMAIL=$ACCOUNT@$PROJECT_ID.iam.gserviceaccount.com

show() {
  gcloud container clusters list --project="$PROJECT_ID" --filter="name=$CLUSTER" --format='value(name)' | sed 's/^/cluster        /'
  gcloud artifacts repositories list --project="$PROJECT_ID" --location="$REGION" --filter="name~/$REPO\$" --format='value(name.basename())' 2>/dev/null | sed 's/^/registry       /'
  gcloud iam service-accounts list --project="$PROJECT_ID" --filter="email=$EMAIL" --format='value(email)' | sed 's/^/account        /'
  gcloud iam workload-identity-pools list --project="$PROJECT_ID" --location=global --filter="name~/$POOL\$" --format='value(name.basename())' | sed 's/^/identity pool  /'
}

if [ "${1:-}" = --delete ]; then
  if gcloud container clusters describe "$CLUSTER" --project="$PROJECT_ID" --region="$REGION" >/dev/null 2>&1; then
    echo "1/4 The shop first, so its public address goes too, then the cluster (about 5 minutes)"
    gcloud container clusters get-credentials "$CLUSTER" --project="$PROJECT_ID" --region="$REGION" 2>/dev/null
    kubectl delete application pizza-shop -n argocd --ignore-not-found
    kubectl delete namespace pizza --ignore-not-found
    gcloud container clusters delete "$CLUSTER" --project="$PROJECT_ID" --region="$REGION" --quiet
  fi
  echo "2/4 The registry and its images"
  gcloud artifacts repositories delete "$REPO" --project="$PROJECT_ID" --location="$REGION" --quiet
  echo "3/4 The identity pool"
  gcloud iam workload-identity-pools delete "$POOL" --project="$PROJECT_ID" --location=global --quiet
  echo "4/4 The pipeline's account"
  gcloud iam service-accounts delete "$EMAIL" --project="$PROJECT_ID" --quiet
fi

LEFT=$(show)
if [ -n "$LEFT" ]; then echo "$LEFT"; else echo "Nothing left."; fi
