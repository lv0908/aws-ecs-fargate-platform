variable "name" {
  description = "Name prefix for the load balancer resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the load balancer in."
  type        = string
}

variable "subnet_ids" {
  description = "Public subnets for the load balancer (at least 2 AZs)."
  type        = list(string)
}

variable "container_port" {
  description = "Port the containers listen on."
  type        = number
}

variable "health_check_path" {
  description = "Path the target group uses to check task health."
  type        = string
  default     = "/health"
}

variable "ingress_cidrs" {
  description = "CIDR ranges allowed to reach the load balancer."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificate_arn" {
  description = "ACM certificate ARN. When set, the ALB serves HTTPS and redirects HTTP to HTTPS."
  type        = string
  default     = null
}

variable "enable_access_logs" {
  description = "Write ALB access logs to an S3 bucket."
  type        = bool
  default     = true
}

variable "access_logs_retention_days" {
  description = "Days to keep ALB access logs."
  type        = number
  default     = 30
}

variable "deletion_protection" {
  description = "Protect the ALB from deletion. Off by default so the demo is easy to destroy."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags for all resources."
  type        = map(string)
  default     = {}
}
