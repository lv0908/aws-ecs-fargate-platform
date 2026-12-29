output "state_bucket" {
  description = "S3 bucket for Terraform state. Set it as the TF_STATE_BUCKET variable in GitHub."
  value       = aws_s3_bucket.state.bucket
}

output "ecr_repository_url" {
  description = "ECR repository for the app image."
  value       = module.ecr.repository_url
}

output "plan_role_arn" {
  description = "Role for pull request runs. Set it as AWS_PLAN_ROLE_ARN in GitHub."
  value       = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  description = "Role for main branch runs. Set it as AWS_APPLY_ROLE_ARN in GitHub."
  value       = aws_iam_role.apply.arn
}

output "github_variables" {
  description = "Repository variables to add in GitHub under Settings > Secrets and variables > Actions > Variables."
  value = {
    AWS_REGION         = var.aws_region
    TF_STATE_BUCKET    = aws_s3_bucket.state.bucket
    ECR_REPOSITORY     = module.ecr.repository_name
    AWS_PLAN_ROLE_ARN  = aws_iam_role.plan.arn
    AWS_APPLY_ROLE_ARN = aws_iam_role.apply.arn
  }
}
