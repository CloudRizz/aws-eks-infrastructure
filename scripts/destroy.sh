#!/usr/bin/env bash
set -euo pipefail

# Resolve the repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

export AWS_PAGER=""

# Validate required CLI tools
for tool in terraform aws kubectl jq; do
    command -v "$tool" >/dev/null || {
        echo "Error: $tool is not installed."
        exit 1
    }
done

# Load bootstrap configuration
source "$ROOT_DIR/scripts/load-env.sh"

# Retrieve project infrastructure identifiers
CLUSTER_NAME=$(terraform -chdir="$ROOT_DIR/terraform" output -raw cluster_name)
VPC_ID=$(terraform -chdir="$ROOT_DIR/terraform" output -raw vpc_id)
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# Verify the active AWS account
if [[ "$ACCOUNT_ID" != "$AWS_ACCOUNT_ID" ]]; then
    echo "Error: Active AWS account does not match bootstrap."
    exit 1
fi

# Validate the expected project state bucket
if [[ "$STATE_BUCKET" != "${PROJECT_NAME}-tfstate-${ACCOUNT_ID}" ]]; then
    echo "Error: Unexpected state bucket."
    exit 1
fi

# Verify state bucket ownership
aws s3api head-bucket \
    --bucket "$STATE_BUCKET" \
    --expected-bucket-owner "$ACCOUNT_ID"

# Validate the expected EKS cluster
if [[ "$CLUSTER_NAME" != "${PROJECT_NAME}-${ENVIRONMENT}-eks" ]]; then
    echo "Error: Unexpected EKS cluster."
    exit 1
fi

# Protect the parent hosted zone
if [[ "$DOMAIN_NAME" != *."$PARENT_DOMAIN" || "$HOSTED_ZONE_ID" == "$PARENT_ZONE_ID" ]]; then
    echo "Error: Unexpected hosted zone."
    exit 1
fi

# Define shared Terraform configuration
TF_ARGS=(
    "-var=aws_region=$AWS_REGION"
    "-var=project_name=$PROJECT_NAME"
    "-var=environment=$ENVIRONMENT"
    "-var=domain_name=$DOMAIN_NAME"
)

# Display the destruction scope
echo
echo "========================================"
echo " AWS EKS Infrastructure Destruction"
echo "========================================"
echo "AWS Account: $ACCOUNT_ID"
echo "AWS Region:  $AWS_REGION"
echo "Project:     $PROJECT_NAME"
echo "Environment: $ENVIRONMENT"
echo "EKS Cluster: $CLUSTER_NAME"
echo "VPC:         $VPC_ID"
echo "Domain:      $DOMAIN_NAME"
echo "Bucket:      $STATE_BUCKET"
echo "========================================"
echo

# Require explicit destruction confirmation
read -r -p "Type DESTROY ALL to permanently remove this project: " CONFIRM

if [[ "$CONFIRM" != "DESTROY ALL" ]]; then
    echo "Destruction cancelled."
    exit 1
fi

# Configure access to the correct Kubernetes cluster
aws eks update-kubeconfig \
    --region "$AWS_REGION" \
    --name "$CLUSTER_NAME"

# Create a protected Terraform state backup directory
umask 077

BACKUP_DIR="$HOME/.terraform-backups/$PROJECT_NAME/$ENVIRONMENT/$(date +%Y%m%d-%H%M%S)"

mkdir -p "$BACKUP_DIR"

# Back up Terraform state before destruction
for directory in bootstrap terraform platform; do
    terraform -chdir="$ROOT_DIR/$directory" state pull \
        > "$BACKUP_DIR/$directory.tfstate"

    jq -e 'type == "object" and has("version") and has("resources")' \
        "$BACKUP_DIR/$directory.tfstate" >/dev/null
done

# Capture the current load balancer hostname
NLB_DNS=$(kubectl get svc nginx-ingress-controller \
    -n nginx-ingress \
    -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

# Retrieve the load balancer ARN
NLB_ARN=$(aws elbv2 describe-load-balancers \
    --region "$AWS_REGION" \
    --query "LoadBalancers[?DNSName=='$NLB_DNS' && VpcId=='$VPC_ID'].LoadBalancerArn | [0]" \
    --output text)

# Validate the load balancer identifier
if [[ -z "$NLB_ARN" || "$NLB_ARN" == "None" ]]; then
    echo "Error: Unable to identify the project load balancer."
    exit 1
fi

# Remove the application Ingress
kubectl delete ingress nginx -n demo \
    --ignore-not-found --timeout=300s

# Remove application certificates
kubectl delete certificate --all -n demo \
    --ignore-not-found --timeout=300s

# Remove the application namespace and workloads
kubectl delete namespace demo \
    --ignore-not-found --timeout=300s

# Remove the certificate issuers
kubectl delete clusterissuer \
    letsencrypt-staging letsencrypt-production \
    --ignore-not-found --timeout=300s

# Wait for ExternalDNS and cert-manager to clean up DNS
for ((attempt=1; attempt<=30; attempt++)); do
    DNS_COUNT=$(aws route53 list-resource-record-sets \
        --hosted-zone-id "$HOSTED_ZONE_ID" \
        --query "length(ResourceRecordSets[?Type!='NS' && Type!='SOA'])" \
        --output text)

    if [[ "$DNS_COUNT" == "0" ]]; then
        break
    fi

    echo "Waiting for DNS cleanup..."
    sleep 10
done

# Stop if unexpected DNS records remain
if [[ "$DNS_COUNT" != "0" ]]; then
    echo "Error: DNS records remain in the hosted zone."
    exit 1
fi

# Remove the project storage class
kubectl delete storageclass gp3 --ignore-not-found

# Ensure no persistent volumes remain
PERSISTENT_VOLUMES=$(kubectl get pv -o name)

if [[ -n "$PERSISTENT_VOLUMES" ]]; then
    echo "Error: Persistent volumes remain."
    exit 1
fi

# Ensure no volume attachments remain
VOLUME_ATTACHMENTS=$(kubectl get volumeattachments -o name)

if [[ -n "$VOLUME_ATTACHMENTS" ]]; then
    echo "Error: Volume attachments remain."
    exit 1
fi

# Remove NGINX while the AWS Load Balancer Controller remains active
terraform -chdir="$ROOT_DIR/platform" destroy \
    "${TF_ARGS[@]}" \
    -target=helm_release.nginx_ingress

# Wait for AWS to remove the network load balancer
aws elbv2 wait load-balancers-deleted \
    --region "$AWS_REGION" \
    --load-balancer-arns "$NLB_ARN"

# Destroy the remaining platform resources
terraform -chdir="$ROOT_DIR/platform" destroy \
    "${TF_ARGS[@]}"

# Destroy the EKS and VPC infrastructure
terraform -chdir="$ROOT_DIR/terraform" destroy \
    "${TF_ARGS[@]}"

# Verify both remote Terraform states are empty
for directory in platform terraform; do
    REMAINING_STATE=$(terraform -chdir="$ROOT_DIR/$directory" state list)

    if [[ -n "$REMAINING_STATE" ]]; then
        echo "Error: Resources remain in $directory state."
        exit 1
    fi
done

# Back up the final remote Terraform states
for directory in platform terraform; do
    terraform -chdir="$ROOT_DIR/$directory" state pull \
        > "$BACKUP_DIR/$directory-final.tfstate"

    jq -e 'type == "object" and .resources == []' \
        "$BACKUP_DIR/$directory-final.tfstate" >/dev/null
done

# Retrieve all state bucket versions and delete markers
aws s3api list-object-versions \
    --bucket "$STATE_BUCKET" \
    --expected-bucket-owner "$ACCOUNT_ID" \
    --output json > "$BACKUP_DIR/bucket-versions.json"

# Validate that the bucket contains only expected project state files
jq -e '
    [(.Versions // [])[], (.DeleteMarkers // [])[]]
    | all(
        .Key == "infrastructure/terraform.tfstate" or
        .Key == "infrastructure/terraform.tfstate.tflock" or
        .Key == "platform/terraform.tfstate" or
        .Key == "platform/terraform.tfstate.tflock"
    )
' "$BACKUP_DIR/bucket-versions.json" >/dev/null

# Stop if an active Terraform state lock exists
if jq -e '
    (.Versions // [])
    | any(.IsLatest == true and (.Key | endswith(".tflock")))
' "$BACKUP_DIR/bucket-versions.json" >/dev/null; then
    echo "Error: An active Terraform state lock exists."
    exit 1
fi

# Prepare versioned object deletion batches
jq -c '
    [(.Versions // [])[], (.DeleteMarkers // [])[]]
    | map({Key, VersionId})
    | . as $objects
    | range(0; length; 1000) as $offset
    | {Objects: $objects[$offset:$offset+1000], Quiet: false}
' "$BACKUP_DIR/bucket-versions.json" \
    > "$BACKUP_DIR/delete-batches.jsonl"

# Delete state object versions and delete markers
while IFS= read -r batch; do
    EXPECTED_COUNT=$(jq '.Objects | length' <<< "$batch")

    RESULT=$(aws s3api delete-objects \
        --bucket "$STATE_BUCKET" \
        --expected-bucket-owner "$ACCOUNT_ID" \
        --delete "$batch" \
        --output json)

    if ! jq -e --argjson expected "$EXPECTED_COUNT" '
        type == "object" and
        ((.Errors // []) | length == 0) and
        ((.Deleted // []) | length == $expected)
    ' <<< "$RESULT" >/dev/null; then
        echo "Error: S3 object deletion failed."
        echo "$RESULT"
        exit 1
    fi
done < "$BACKUP_DIR/delete-batches.jsonl"

# Verify the versioned state bucket is empty
REMAINING=$(aws s3api list-object-versions \
    --bucket "$STATE_BUCKET" \
    --expected-bucket-owner "$ACCOUNT_ID" \
    --output json \
    | jq '((.Versions // []) + (.DeleteMarkers // [])) | length')

if [[ "$REMAINING" != "0" ]]; then
    echo "Error: State bucket is not empty."
    exit 1
fi

# Destroy the bootstrap infrastructure
terraform -chdir="$ROOT_DIR/bootstrap" destroy \
    -var="aws_region=$AWS_REGION" \
    -var="project_name=$PROJECT_NAME" \
    -var="environment=$ENVIRONMENT" \
    -var="parent_domain=$PARENT_DOMAIN" \
    -var="subdomain=$DOMAIN_NAME"

# Verify the bootstrap Terraform state is empty
REMAINING_STATE=$(terraform -chdir="$ROOT_DIR/bootstrap" state list)

if [[ -n "$REMAINING_STATE" ]]; then
    echo "Error: Bootstrap resources remain."
    exit 1
fi

# Verify the parent hosted zone remains available
aws route53 get-hosted-zone \
    --id "$PARENT_ZONE_ID" >/dev/null

# Display the destruction summary
echo
echo "========================================"
echo " Infrastructure Destruction Complete"
echo "========================================"
echo "Project:     $PROJECT_NAME"
echo "Environment: $ENVIRONMENT"
echo "State backups: $BACKUP_DIR"
echo "Parent hosted zone preserved."
echo "Perform final AWS resource verification."
echo "========================================"