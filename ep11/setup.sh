#!/usr/bin/env bash
# The Google Cloud side in commands, for people who prefer the terminal to the console.
# Usage: PROJECT_ID=your-project REPO_ID=your-github-repo-id bash setup.sh
set -euo pipefail
PROJECT_ID=${PROJECT_ID:?Set PROJECT_ID to your Google Cloud project}
REPO_ID=${REPO_ID:?Set REPO_ID, it is the id field on https://api.github.com/repos/OWNER/pizza-shop-gitops}
REGION=${REGION:-us-central1}
CLUSTER=${CLUSTER:-pizza-cluster}
REPO=${REPO:-pizza-shop}
POOL=${POOL:-pizza-github}
ACCOUNT=${ACCOUNT:-pizza-ci}
EMAIL=$ACCOUNT@$PROJECT_ID.iam.gserviceaccount.com
NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')

echo "1/5 Turn on the APIs"
gcloud services enable --project="$PROJECT_ID" container.googleapis.com artifactregistry.googleapis.com \
  iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com

echo "2/5 A registry for the images"
gcloud artifacts repositories create "$REPO" --project="$PROJECT_ID" --location="$REGION" --repository-format=docker

echo "3/5 An account for the pipeline, allowed to push to this one registry"
gcloud iam service-accounts create "$ACCOUNT" --project="$PROJECT_ID" --display-name="Pizza Shop CI"
until gcloud iam service-accounts describe "$EMAIL" --project="$PROJECT_ID" >/dev/null 2>&1; do sleep 3; done
gcloud artifacts repositories add-iam-policy-binding "$REPO" --project="$PROJECT_ID" --location="$REGION" \
  --member="serviceAccount:$EMAIL" --role=roles/artifactregistry.writer >/dev/null

echo "4/5 Trust GitHub, but only this repo and only its main branch"
gcloud iam workload-identity-pools create "$POOL" --project="$PROJECT_ID" --location=global
gcloud iam workload-identity-pools providers create-oidc github-actions --project="$PROJECT_ID" --location=global \
  --workload-identity-pool="$POOL" --issuer-uri=https://token.actions.githubusercontent.com \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id" \
  --attribute-condition="assertion.repository_id == '$REPO_ID' && assertion.ref == 'refs/heads/main'"
gcloud iam service-accounts add-iam-policy-binding "$EMAIL" --project="$PROJECT_ID" --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/attribute.repository_id/$REPO_ID" >/dev/null

echo "5/5 A GKE Autopilot cluster (about 6 to 10 minutes)"
gcloud container clusters create-auto "$CLUSTER" --project="$PROJECT_ID" --region="$REGION"
gcloud container clusters get-credentials "$CLUSTER" --project="$PROJECT_ID" --region="$REGION"

echo "Done. For the workflow file:"
echo "  workload_identity_provider: projects/$NUMBER/locations/global/workloadIdentityPools/$POOL/providers/github-actions"
echo "  service_account: $EMAIL"
