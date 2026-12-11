#!/usr/bin/env bash
# One-time setup, run from a laptop by the account owner:
#   1. terraform apply infra/bootstrap (state storage, GitHub OIDC, budgets)
#   2. move the bootstrap state into the S3 bucket it just created
#   3. store the resulting identifiers as GitHub repository variables
# Extra arguments are passed to terraform apply (e.g. -auto-approve).
# Prerequisites: aws login, gcloud auth application-default login,
#   az login --allow-no-subscriptions --tenant <entra-tenant>, gh auth login, infra/bootstrap/terraform.tfvars
set -euo pipefail
cd "$(dirname "$0")/../infra/bootstrap"

[ -f terraform.tfvars ] || { echo "Create infra/bootstrap/terraform.tfvars first (see terraform.tfvars.example)"; exit 1; }

region=$(sed -n 's/^aws_region *= *"\(.*\)"/\1/p' terraform.tfvars)
region=${region:-eu-north-1}
account=$(aws sts get-caller-identity --query Account --output text)
bucket="photogallery-tfstate-${account}"

if aws s3api head-bucket --bucket "$bucket" 2>/dev/null; then
  echo "State bucket exists -> using remote state"
  terraform init -input=false -reconfigure -backend-config="bucket=$bucket" -backend-config="region=$region"
  terraform apply "$@"
else
  echo "First run -> local state, migrated to S3 afterwards"
  printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf
  trap 'rm -f backend_override.tf' EXIT
  terraform init -input=false -reconfigure
  terraform apply "$@"
  rm -f backend_override.tf
  terraform init -input=false -migrate-state -force-copy \
    -backend-config="bucket=$bucket" -backend-config="region=$region"
  rm -f terraform.tfstate terraform.tfstate.backup
fi

echo "Setting GitHub repository variables (identifiers only, no secrets)"
terraform output -json github_variables | python3 -c '
import json, subprocess, sys
for k, v in json.load(sys.stdin).items():
    subprocess.run(["gh", "variable", "set", k, "--body", v], check=True)
    print("  set", k)
'
