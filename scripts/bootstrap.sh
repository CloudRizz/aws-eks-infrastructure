#!/usr/bin/env bash

# Stop execution if a command fails
set -euo pipefail

# Resolve the repository root from the script location
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Initialise Terraform and download required providers
terraform -chdir="$ROOT_DIR/bootstrap" init

# Validate Terraform formatting
terraform -chdir="$ROOT_DIR/bootstrap" fmt -check

# Validate Terraform configuration
terraform -chdir="$ROOT_DIR/bootstrap" validate

# Generate a deployment plan for review
terraform -chdir="$ROOT_DIR/bootstrap" plan -out=bootstrap.tfplan

# Apply the reviewed plan with interactive confirmation
read -r -p "Apply bootstrap infrastructure? (yes/no): " CONFIRM

if [[ "$CONFIRM" == "yes" ]]; then
    terraform -chdir="$ROOT_DIR/bootstrap" apply bootstrap.tfplan
else
    echo "Bootstrap deployment cancelled."
    exit 1
fi
