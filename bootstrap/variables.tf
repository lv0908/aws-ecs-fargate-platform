variable "aws_region" {
  description = "AWS region for the state bucket, ECR and the deployed environment."
  type        = string
  default     = "eu-west-1"
}

variable "project" {
  description = "Project name. The pipeline can only manage resources whose names start with this."
  type        = string
  default     = "fargate-demo"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,19}$", var.project))
    error_message = "Use 3 to 20 lowercase letters, numbers or hyphens, starting with a letter."
  }
}

variable "github_owner" {
  description = "GitHub user or organisation that owns the repository."
  type        = string
  default     = "lv0908"
}

variable "github_repo" {
  description = "GitHub repository name."
  type        = string
  default     = "aws-ecs-fargate-platform"
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set to false if the account already has one for token.actions.githubusercontent.com."
  type        = bool
  default     = true
}

variable "allow_force_destroy" {
  description = "Let terraform destroy remove the state bucket and ECR repository even when they hold files. Handy for a demo. Keep false for real setups."
  type        = bool
  default     = true
}
