#!/usr/bin/env bash
# Deletes everything this lesson created in AWS.
# If a check fails, its error is printed instead of "Nothing left."
# Usage: bash cleanup.sh                     shows what is there
#        bash cleanup.sh --delete            deletes the shop, cluster, registry, pipeline role and network
#        bash cleanup.sh --delete --shared   also deletes the GitHub provider and the two EKS roles.
#                                            Other projects in the same account may use those three.
set -uo pipefail
CLUSTER=${CLUSTER:-pizza-cluster}
REPO=${REPO:-pizza-shop/storefront-ui}
ROLE=${ROLE:-pizza-ci}
NAME=${NAME:-pizza}
export AWS_REGION=${AWS_REGION:-us-east-1}
export AWS_PAGER=""
ACCOUNT=$(aws sts get-caller-identity --query Account --output text) || exit 1
PROVIDER=arn:aws:iam::$ACCOUNT:oidc-provider/token.actions.githubusercontent.com

list() { aws "$@" --output text | tr '\t' '\n' | grep -v -e '^None$' -e '^$'; }
vpcs() { list ec2 describe-vpcs --filters "Name=tag:Name,Values=$NAME-vpc" --query 'Vpcs[].VpcId'; }
nats() { list ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$1" "Name=state,Values=pending,available,deleting" --query 'NatGateways[].NatGatewayId'; }
addresses() { list ec2 describe-addresses --filters "Name=tag:Name,Values=$NAME-eip*" --query 'Addresses[].AllocationId'; }
balancers() { list elbv2 describe-load-balancers --query "LoadBalancers[?VpcId=='$1'].LoadBalancerName"; }
nodes() {
  list ec2 describe-instances --include-managed-resources \
    --filters "Name=vpc-id,Values=$1" "Name=instance-state-name,Values=pending,running,shutting-down,stopping,stopped" \
    --query 'Reservations[].Instances[].InstanceId'
}
roles() { list iam list-roles --query "Roles[?RoleName=='$1'].RoleName"; }

delete_role() {
  [ -n "$(roles "$1")" ] || return 0
  for P in $(list iam list-attached-role-policies --role-name "$1" --query 'AttachedPolicies[].PolicyArn'); do
    aws iam detach-role-policy --role-name "$1" --policy-arn "$P"
  done
  for P in $(list iam list-role-policies --role-name "$1" --query 'PolicyNames[]'); do
    aws iam delete-role-policy --role-name "$1" --policy-name "$P"
  done
  aws iam delete-role --role-name "$1"
}

delete_network() {
  USED=$(list ec2 describe-nat-gateways --filter "Name=vpc-id,Values=$1" "Name=state,Values=pending,available,deleting" --query 'NatGateways[].NatGatewayAddresses[].AllocationId')
  for N in $(nats "$1"); do
    aws ec2 delete-nat-gateway --nat-gateway-id "$N" >/dev/null
    aws ec2 wait nat-gateway-deleted --nat-gateway-ids "$N"
  done
  for A in $( (echo "$USED"; addresses) | sort -u); do aws ec2 release-address --allocation-id "$A"; done
  for E in $(list ec2 describe-vpc-endpoints --filters "Name=vpc-id,Values=$1" --query 'VpcEndpoints[].VpcEndpointId'); do
    aws ec2 delete-vpc-endpoints --vpc-endpoint-ids "$E" >/dev/null
  done
  for S in $(list ec2 describe-subnets --filters "Name=vpc-id,Values=$1" --query 'Subnets[].SubnetId'); do
    aws ec2 delete-subnet --subnet-id "$S"
  done
  for T in $(list ec2 describe-route-tables --filters "Name=vpc-id,Values=$1" --query 'RouteTables[?!(Associations[?Main])].RouteTableId'); do
    aws ec2 delete-route-table --route-table-id "$T"
  done
  for G in $(list ec2 describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$1" --query 'InternetGateways[].InternetGatewayId'); do
    aws ec2 detach-internet-gateway --internet-gateway-id "$G" --vpc-id "$1"
    aws ec2 delete-internet-gateway --internet-gateway-id "$G"
  done
  for G in $(list ec2 describe-security-groups --filters "Name=vpc-id,Values=$1" --query "SecurityGroups[?GroupName!='default'].GroupId"); do
    aws ec2 delete-security-group --group-id "$G" >/dev/null
  done
  aws ec2 delete-vpc --vpc-id "$1"
}

show() {
  list eks list-clusters --query "clusters[?@=='$CLUSTER']" | sed 's/^/cluster          /'
  list ecr describe-repositories --query "repositories[?repositoryName=='$REPO'].repositoryName" | sed 's/^/registry         /'
  roles "$ROLE" | sed 's/^/pipeline role    /'
  for V in $(vpcs); do
    echo "network          $V"
    nodes "$V" | sed 's/^/node             /'
    balancers "$V" | sed 's/^/load balancer    /'
    nats "$V" | sed 's/^/NAT gateway      /'
  done
  addresses | sed 's/^/public address   /'
  roles AmazonEKSAutoClusterRole | sed 's/^/shared role      /'
  roles AmazonEKSAutoNodeRole | sed 's/^/shared role      /'
  list iam list-open-id-connect-providers --query "OpenIDConnectProviderList[?Arn=='$PROVIDER'].Arn" | sed 's/^/shared provider  /'
}

if [ "${1:-}" = --delete ]; then
  if aws eks describe-cluster --name "$CLUSTER" >/dev/null 2>&1; then
    echo "1/5 The shop first, so its load balancer goes too"
    aws eks update-kubeconfig --name "$CLUSTER" >/dev/null
    kubectl delete application pizza-shop -n argocd --ignore-not-found
    kubectl delete namespace pizza --ignore-not-found
    for V in $(vpcs); do
      for _ in $(seq 30); do [ -z "$(balancers "$V")" ] && break; sleep 10; done
      if [ -n "$(balancers "$V")" ]; then echo "The load balancer is still there. Stopping, so it is not left behind."; exit 1; fi
    done
    echo "2/5 The cluster and its nodes (about 10 minutes)"
    aws eks delete-cluster --name "$CLUSTER" >/dev/null
    aws eks wait cluster-deleted --name "$CLUSTER"
  fi
  echo "3/5 The registry and its images"
  aws ecr delete-repository --repository-name "$REPO" --force >/dev/null
  echo "4/5 The pipeline's role"
  delete_role "$ROLE"
  echo "5/5 The network, its NAT gateway and its public address"
  for V in $(vpcs); do delete_network "$V"; done
  if [ "${2:-}" = --shared ]; then
    echo "Shared: the GitHub provider and the two EKS roles"
    aws iam delete-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER"
    delete_role AmazonEKSAutoClusterRole
    delete_role AmazonEKSAutoNodeRole
  fi
fi

LEFT=$(show 2>&1)
if [ -n "$LEFT" ]; then echo "$LEFT"; else echo "Nothing left."; fi
