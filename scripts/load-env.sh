#!/usr/bin/env bash

# Resolve the project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Retrieve bootstrap configuration
STATE_BUCKET=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw state_bucket_name) || return 1
HOSTED_ZONE_ID=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw hosted_zone_id) || return 1
DOMAIN_NAME=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw domain_name) || return 1
AWS_REGION=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw aws_region) || return 1
PROJECT_NAME=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw project_name) || return 1
ENVIRONMENT=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw environment) || return 1
PARENT_DOMAIN=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw parent_domain) || return 1
PARENT_ZONE_ID=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw parent_hosted_zone_id) || return 1
AWS_ACCOUNT_ID=$(terraform -chdir="$PROJECT_ROOT/bootstrap" output -raw aws_account_id) || return 1

# Validate required configuration
for variable in STATE_BUCKET HOSTED_ZONE_ID DOMAIN_NAME AWS_REGION \
    PROJECT_NAME ENVIRONMENT PARENT_DOMAIN PARENT_ZONE_ID AWS_ACCOUNT_ID; do
    if [[ -z "${!variable}" ]]; then
        echo "Error: Missing configuration: $variable"
        return 1
    fi
done

# Export project configuration
export STATE_BUCKET HOSTED_ZONE_ID DOMAIN_NAME AWS_REGION
export PROJECT_NAME ENVIRONMENT PARENT_DOMAIN PARENT_ZONE_ID AWS_ACCOUNT_ID

# Configure shared Terraform variables
export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_project_name="$PROJECT_NAME"
export TF_VAR_environment="$ENVIRONMENT"
export TF_VAR_domain_name="$DOMAIN_NAME"

# Display loaded configuration
echo "Project:     $PROJECT_NAME"
echo "Environment: $ENVIRONMENT"
echo "AWS Region:  $AWS_REGION"
echo "Domain:      $DOMAIN_NAME"
echo "State Bucket: $STATE_BUCKET"