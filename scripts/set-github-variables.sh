#!/usr/bin/env bash
# Copies the bootstrap outputs into GitHub repository variables.
# Run from the repository root after "terraform apply" in bootstrap/.
# Needs the GitHub CLI (gh), signed in with access to the repository.
#
#   ./scripts/set-github-variables.sh lv0908/aws-ecs-fargate-platform
set -euo pipefail

repo="${1:?Usage: $0 <owner>/<repo>}"

vars_json=$(terraform -chdir=bootstrap output -json github_variables)

for name in AWS_REGION TF_STATE_BUCKET ECR_REPOSITORY AWS_PLAN_ROLE_ARN AWS_APPLY_ROLE_ARN; do
  value=$(printf '%s' "$vars_json" | jq -r --arg n "$name" '.[$n]')
  echo "Setting $name"
  gh variable set "$name" --repo "$repo" --body "$value"
done

echo "Done. These are variables, not secrets: none of them is a credential."
