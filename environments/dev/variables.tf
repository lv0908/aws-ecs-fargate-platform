variable "aws_region" {
  description = "AWS region to deploy to."
  type        = string
  default     = "eu-west-1"
}

variable "project" {
  description = "Project name. Must match the project name used in bootstrap, because the pipeline's IAM permissions are scoped to it."
  type        = string
  default     = "fargate-demo"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,19}$", var.project))
    error_message = "Use 3 to 20 lowercase letters, numbers or hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "repository" {
  description = "Source repository, added as a tag on every resource."
  type        = string
  default     = "aws-ecs-fargate-platform"
}

variable "image_tag" {
  description = "Tag of the image in ECR to deploy. The pipeline sets this to the git tree hash of the app folder."
  type        = string
}

variable "ecr_repository_name" {
  description = "ECR repository created by bootstrap. Defaults to <project>-app."
  type        = string
  default     = null
}

variable "enable_nat_gateway" {
  description = "Run tasks in private subnets behind one NAT gateway (about 35 USD a month extra)."
  type        = bool
  default     = false
}

variable "use_fargate_spot" {
  description = "Run tasks on Fargate Spot to save money."
  type        = bool
  default     = false
}

variable "allowed_cidrs" {
  description = "CIDR ranges allowed to reach the load balancer."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS. Leave null to serve HTTP only."
  type        = string
  default     = null
}

variable "alarm_email" {
  description = "Email for alarm notifications. Leave empty to skip."
  type        = string
  default     = ""
}
