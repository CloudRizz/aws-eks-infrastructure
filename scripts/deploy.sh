#!/usr/bin/env bash
set -euo pipefail

# Resolve the repository root
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Disable AWS CLI pagination prompts
export AWS_PAGER=""

# Validate required CLI tools
for tool in terraform aws kubectl helm envsubst curl; do
    command -v "$tool" >/dev/null || {
        echo "Error: $tool is not installed."
        exit 1
    }
done

# Load bootstrap configuration
source "$ROOT_DIR/scripts/load-env.sh"

# Validate required local configuration files
for file in terraform/terraform.tfvars kubernetes/secret.yaml; do
    if [[ ! -s "$ROOT_DIR/$file" ]]; then
        echo "Error: Missing or empty file: $file"
        exit 1
    fi
done

# Verify the active AWS account
ACCOUNT_ID=$(aws sts get-caller-identity \
    --query Account \
    --output text)

if [[ "$ACCOUNT_ID" != "$AWS_ACCOUNT_ID" ]]; then
    echo "Error: Active AWS account does not match bootstrap."
    exit 1
fi

# Verify ownership of the remote state bucket
aws s3api head-bucket \
    --bucket "$STATE_BUCKET" \
    --region "$AWS_REGION" \
    --expected-bucket-owner "$AWS_ACCOUNT_ID"

# Display deployment configuration
echo
echo "========================================"
echo " AWS EKS Infrastructure Deployment"
echo "========================================"
echo "Account:     $ACCOUNT_ID"
echo "Region:      $AWS_REGION"
echo "Project:     $PROJECT_NAME"
echo "Environment: $ENVIRONMENT"
echo "Domain:      $DOMAIN_NAME"
echo "========================================"
echo

# Initialise and deploy a Terraform configuration
deploy_terraform() {
    local directory="$1"
    local state_key="$2"
    local confirm

    echo
    echo "Deploying Terraform layer: $directory"

    terraform -chdir="$ROOT_DIR/$directory" init \
        -backend-config="bucket=$STATE_BUCKET" \
        -backend-config="key=$state_key" \
        -backend-config="region=$AWS_REGION" \
        -backend-config="encrypt=true" \
        -backend-config="use_lockfile=true"

    terraform -chdir="$ROOT_DIR/$directory" fmt -check -recursive

    terraform -chdir="$ROOT_DIR/$directory" validate

    # Enforce shared bootstrap configuration
    terraform -chdir="$ROOT_DIR/$directory" plan \
        -var="aws_region=$AWS_REGION" \
        -var="project_name=$PROJECT_NAME" \
        -var="environment=$ENVIRONMENT" \
        -var="domain_name=$DOMAIN_NAME" \
        -out=deploy.tfplan

    read -r -p "Apply $directory deployment? (yes/no): " confirm

    if [[ "$confirm" != "yes" ]]; then
        echo "Deployment cancelled."
        exit 1
    fi

    terraform -chdir="$ROOT_DIR/$directory" apply deploy.tfplan

    # Remove the applied Terraform plan
    rm -f "$ROOT_DIR/$directory/deploy.tfplan"
}

# Deploy the VPC and EKS infrastructure
deploy_terraform terraform infrastructure/terraform.tfstate

# Retrieve the deployed EKS cluster name
CLUSTER_NAME=$(terraform -chdir="$ROOT_DIR/terraform" output -raw cluster_name)

# Verify the expected cluster name
if [[ "$CLUSTER_NAME" != "${PROJECT_NAME}-${ENVIRONMENT}-eks" ]]; then
    echo "Error: Unexpected EKS cluster name."
    exit 1
fi

# Configure Kubernetes access
aws eks update-kubeconfig \
    --region "$AWS_REGION" \
    --name "$CLUSTER_NAME"

# Wait for worker nodes to become ready
kubectl wait \
    --for=condition=Ready \
    nodes --all \
    --timeout=300s

# Deploy the platform controllers
deploy_terraform platform platform/terraform.tfstate

# Create the application namespace
kubectl apply -f "$ROOT_DIR/kubernetes/namespace.yaml"

# Deploy the application configuration and workload
for manifest in configmap secret deployment service; do
    kubectl apply -f "$ROOT_DIR/kubernetes/$manifest.yaml"
done

# Wait for the application deployment
kubectl rollout status deployment/nginx \
    -n demo \
    --timeout=300s

# Deploy the certificate issuers
for issuer in staging production; do
    envsubst '${HOSTED_ZONE_ID} ${DOMAIN_NAME}' \
        < "$ROOT_DIR/kubernetes/cluster-issuer-$issuer.yaml.tpl" \
        | kubectl apply -f -

    kubectl wait \
        --for=condition=Ready \
        "clusterissuer/letsencrypt-$issuer" \
        --timeout=120s
done

# Validate the rendered Ingress configuration
envsubst '${DOMAIN_NAME}' \
    < "$ROOT_DIR/kubernetes/ingress.yaml.tpl" \
    | kubectl apply --dry-run=server -f -

# Deploy the Ingress and request the production certificate
envsubst '${DOMAIN_NAME}' \
    < "$ROOT_DIR/kubernetes/ingress.yaml.tpl" \
    | kubectl apply -f -

# Wait for cert-manager to create the certificate
kubectl wait \
    --for=create \
    certificate/nginx-production-tls \
    -n demo \
    --timeout=120s

# Wait for production certificate issuance
kubectl wait \
    --for=condition=Ready \
    certificate/nginx-production-tls \
    -n demo \
    --timeout=600s

# Verify publicly trusted HTTPS connectivity
curl --fail --silent --show-error \
    --retry 12 \
    --retry-all-errors \
    --retry-delay 10 \
    --connect-timeout 10 \
    --max-time 30 \
    "https://nginx.${DOMAIN_NAME}"

# Display the final deployment status
echo
echo "========================================"
echo " Deployment Validation"
echo "========================================"

kubectl get nodes
kubectl get pods -A
kubectl get deployments -A
helm list -A
kubectl get clusterissuers
kubectl get ingress,certificate -n demo

# Display the deployment summary
echo
echo "========================================"
echo " Deployment Complete"
echo "========================================"
echo "Project:     $PROJECT_NAME"
echo "Environment: $ENVIRONMENT"
echo "Cluster:     $CLUSTER_NAME"
echo "Region:      $AWS_REGION"
echo "Application: https://nginx.${DOMAIN_NAME}"
echo "========================================"