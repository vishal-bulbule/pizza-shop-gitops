#!/usr/bin/env bash
# The AWS side in commands, for people who prefer the terminal to the console.
# Usage: GITHUB_OWNER=you OWNER_ID=your-github-id REPO_ID=your-repo-id bash setup.sh
# Both IDs are on https://api.github.com/repos/OWNER/pizza-shop-gitops (id, and id inside owner).
set -euo pipefail
GITHUB_OWNER=${GITHUB_OWNER:?Set GITHUB_OWNER to your GitHub user name}
OWNER_ID=${OWNER_ID:?Set OWNER_ID to the numeric ID of that user}
REPO_ID=${REPO_ID:?Set REPO_ID to the numeric ID of your repo}
GITHUB_REPO=${GITHUB_REPO:-pizza-shop-gitops}
CLUSTER=${CLUSTER:-pizza-cluster}
REPO=${REPO:-pizza-shop/storefront-ui}
ROLE=${ROLE:-pizza-ci}
NAME=${NAME:-pizza}
export AWS_REGION=${AWS_REGION:-us-east-1}
export AWS_PAGER=""
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
HERE=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

tags() { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2}]"; }
subnet() {
  aws ec2 create-subnet --vpc-id "$VPC" --availability-zone "$1" --cidr-block "$2" \
    --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=$3},{Key=$4,Value=1}]" \
    --query Subnet.SubnetId --output text
}

echo "1/6 A network: two public and two private subnets, one NAT gateway"
VPC=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --tag-specifications "$(tags vpc "$NAME-vpc")" --query Vpc.VpcId --output text)
aws ec2 modify-vpc-attribute --vpc-id "$VPC" --enable-dns-hostnames
PUBLIC1=$(subnet "${AWS_REGION}a" 10.0.0.0/20 "$NAME-subnet-public1" kubernetes.io/role/elb)
PUBLIC2=$(subnet "${AWS_REGION}b" 10.0.16.0/20 "$NAME-subnet-public2" kubernetes.io/role/elb)
PRIVATE1=$(subnet "${AWS_REGION}a" 10.0.128.0/20 "$NAME-subnet-private1" kubernetes.io/role/internal-elb)
PRIVATE2=$(subnet "${AWS_REGION}b" 10.0.144.0/20 "$NAME-subnet-private2" kubernetes.io/role/internal-elb)
IGW=$(aws ec2 create-internet-gateway --tag-specifications "$(tags internet-gateway "$NAME-igw")" --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --internet-gateway-id "$IGW" --vpc-id "$VPC"
EIP=$(aws ec2 allocate-address --domain vpc --tag-specifications "$(tags elastic-ip "$NAME-eip")" --query AllocationId --output text)
NAT=$(aws ec2 create-nat-gateway --subnet-id "$PUBLIC1" --allocation-id "$EIP" --tag-specifications "$(tags natgateway "$NAME-nat")" --query NatGateway.NatGatewayId --output text)
aws ec2 wait nat-gateway-available --nat-gateway-ids "$NAT"
PUBLIC_ROUTES=$(aws ec2 create-route-table --vpc-id "$VPC" --tag-specifications "$(tags route-table "$NAME-rtb-public")" --query RouteTable.RouteTableId --output text)
PRIVATE_ROUTES=$(aws ec2 create-route-table --vpc-id "$VPC" --tag-specifications "$(tags route-table "$NAME-rtb-private")" --query RouteTable.RouteTableId --output text)
aws ec2 create-route --route-table-id "$PUBLIC_ROUTES" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW" >/dev/null
aws ec2 create-route --route-table-id "$PRIVATE_ROUTES" --destination-cidr-block 0.0.0.0/0 --nat-gateway-id "$NAT" >/dev/null
for S in "$PUBLIC1" "$PUBLIC2"; do aws ec2 associate-route-table --route-table-id "$PUBLIC_ROUTES" --subnet-id "$S" >/dev/null; done
for S in "$PRIVATE1" "$PRIVATE2"; do aws ec2 associate-route-table --route-table-id "$PRIVATE_ROUTES" --subnet-id "$S" >/dev/null; done

echo "2/6 A registry for the images"
aws ecr create-repository --repository-name "$REPO" --image-tag-mutability IMMUTABLE >/dev/null

echo "3/6 Trust GitHub as an identity provider"
PROVIDER=arn:aws:iam::$ACCOUNT:oidc-provider/token.actions.githubusercontent.com
if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER" >/dev/null 2>&1; then
  aws iam create-open-id-connect-provider --url https://token.actions.githubusercontent.com --client-id-list sts.amazonaws.com >/dev/null
fi

echo "4/6 A role for one repo and one branch, allowed to push to this one registry"
sed -e "s/992382576275/$ACCOUNT/" \
  -e "s|repo:.*:ref:|repo:$GITHUB_OWNER@$OWNER_ID/$GITHUB_REPO@$REPO_ID:ref:|" \
  "$HERE/finished/iam/trust-policy.json" > "$TMP/trust.json"
sed -e "s/992382576275/$ACCOUNT/" -e "s/us-east-1/$AWS_REGION/" -e "s|repository/.*\"|repository/$REPO\"|" \
  "$HERE/finished/iam/push-policy.json" > "$TMP/push.json"
aws iam create-role --role-name "$ROLE" --assume-role-policy-document "file://$TMP/trust.json" >/dev/null
aws iam put-role-policy --role-name "$ROLE" --policy-name pizza-push --policy-document "file://$TMP/push.json"

echo "5/6 The two roles that EKS Auto Mode needs"
cat > "$TMP/cluster.json" <<'JSON'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"eks.amazonaws.com"},"Action":["sts:AssumeRole","sts:TagSession"]}]}
JSON
cat > "$TMP/node.json" <<'JSON'
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}
JSON
if ! aws iam get-role --role-name AmazonEKSAutoClusterRole >/dev/null 2>&1; then
  aws iam create-role --role-name AmazonEKSAutoClusterRole --assume-role-policy-document "file://$TMP/cluster.json" >/dev/null
  for P in AmazonEKSClusterPolicy AmazonEKSComputePolicy AmazonEKSBlockStoragePolicyV2 AmazonEKSLoadBalancingPolicy AmazonEKSNetworkingPolicy; do
    aws iam attach-role-policy --role-name AmazonEKSAutoClusterRole --policy-arn "arn:aws:iam::aws:policy/$P"
  done
fi
if ! aws iam get-role --role-name AmazonEKSAutoNodeRole >/dev/null 2>&1; then
  aws iam create-role --role-name AmazonEKSAutoNodeRole --assume-role-policy-document "file://$TMP/node.json" >/dev/null
  for P in AmazonEKSWorkerNodeMinimalPolicy AmazonEC2ContainerRegistryPullOnly; do
    aws iam attach-role-policy --role-name AmazonEKSAutoNodeRole --policy-arn "arn:aws:iam::aws:policy/$P"
  done
fi
sleep 15

echo "6/6 An EKS Auto Mode cluster (up to 15 minutes)"
aws eks create-cluster --name "$CLUSTER" \
  --role-arn "arn:aws:iam::$ACCOUNT:role/AmazonEKSAutoClusterRole" \
  --resources-vpc-config "subnetIds=$PRIVATE1,$PRIVATE2,endpointPublicAccess=true,endpointPrivateAccess=true" \
  --compute-config "{\"enabled\":true,\"nodeRoleArn\":\"arn:aws:iam::$ACCOUNT:role/AmazonEKSAutoNodeRole\",\"nodePools\":[\"general-purpose\",\"system\"]}" \
  --kubernetes-network-config '{"elasticLoadBalancing":{"enabled":true}}' \
  --storage-config '{"blockStorage":{"enabled":true}}' \
  --access-config '{"authenticationMode":"API"}' >/dev/null
aws eks wait cluster-active --name "$CLUSTER"
aws eks update-kubeconfig --name "$CLUSTER"

echo "Done. For the files in this lesson:"
echo "  image:          $ACCOUNT.dkr.ecr.$AWS_REGION.amazonaws.com/$REPO"
echo "  role-to-assume: arn:aws:iam::$ACCOUNT:role/$ROLE"
