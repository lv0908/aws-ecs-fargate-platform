variable "name" {
  description = "Name prefix for the cluster, service and related resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC the tasks run in."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the tasks."
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Give each task a public IP. Needed when tasks run in public subnets without a NAT gateway."
  type        = bool
  default     = false
}

variable "alb_security_group_id" {
  description = "Security group of the load balancer. Only this group can reach the tasks."
  type        = string
}

variable "target_group_arn" {
  description = "Target group the service registers tasks in."
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN of the ECR repository the image comes from. The execution role can only pull from this repository."
  type        = string
}

variable "container_image" {
  description = "Full image reference, for example 123456789012.dkr.ecr.eu-west-1.amazonaws.com/app:abc123."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
  default     = 8080
}

variable "health_check_command" {
  description = "Container health check command."
  type        = list(string)
  default     = ["CMD-SHELL", "wget -q -O /dev/null http://localhost:8080/health || exit 1"]
}

variable "environment" {
  description = "Plain environment variables for the container. Don't put secrets here."
  type        = map(string)
  default     = {}
}

variable "cpu" {
  description = "Task CPU units (256 = 0.25 vCPU)."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory in MiB."
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of tasks to start with. Autoscaling takes over after the first apply."
  type        = number
  default     = 1
}

variable "min_capacity" {
  description = "Lowest number of tasks autoscaling can set."
  type        = number
  default     = 1
}

variable "max_capacity" {
  description = "Highest number of tasks autoscaling can set."
  type        = number
  default     = 3
}

variable "cpu_target_percent" {
  description = "Average CPU the service scales to keep."
  type        = number
  default     = 60
}

variable "memory_target_percent" {
  description = "Average memory the service scales to keep."
  type        = number
  default     = 75
}

variable "use_fargate_spot" {
  description = "Run tasks on Fargate Spot. Much cheaper, but AWS can stop tasks with two minutes' notice."
  type        = bool
  default     = false
}

variable "container_insights" {
  description = "Turn on CloudWatch Container Insights for the cluster. Adds a few USD a month in metrics."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Days to keep container logs."
  type        = number
  default     = 14
}

variable "tags" {
  description = "Extra tags for all resources."
  type        = map(string)
  default     = {}
}
