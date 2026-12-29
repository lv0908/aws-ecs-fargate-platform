#!/usr/bin/env bash
# Removes everything this project created, from your own machine.
# 1. environments/dev (load balancer, ECS, VPC, alarms)
# 2. bootstrap (state bucket, ECR repository, GitHub roles)
#
# Uses your current AWS credentials, for example an SSO profile:
#   AWS_PROFILE=my-sandbox ./scripts/destroy-all.sh
set -euo pipefail

cd "$(dirname "$0")/.."

bucket=$(terraform -chdir=bootstrap output -raw state_bucket)
region=$(terraform -chdir=bootstrap output -json github_variables | jq -r '.AWS_REGION')

echo "This deletes the dev environment and the bootstrap stack in $region."
read -r -p 'Type "destroy" to go on: ' answer
[ "$answer" = "destroy" ] || { echo "Stopped."; exit 1; }

terraform -chdir=environments/dev init -input=false \
  -backend-config="bucket=$bucket" -backend-config="region=$region"
terraform -chdir=environments/dev destroy -auto-approve \
  -var "aws_region=$region" -var "image_tag=destroy"

terraform -chdir=bootstrap destroy -auto-approve -var "aws_region=$region"

echo "All removed."
