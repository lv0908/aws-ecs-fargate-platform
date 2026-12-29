variable "name" {
  description = "Name prefix for alarms, the dashboard and the SNS topic."
  type        = string
}

variable "cluster_name" {
  description = "ECS cluster name."
  type        = string
}

variable "service_name" {
  description = "ECS service name."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ARN suffix of the load balancer."
  type        = string
}

variable "target_group_arn_suffix" {
  description = "ARN suffix of the target group."
  type        = string
}

variable "log_group_name" {
  description = "Container log group, shown on the dashboard."
  type        = string
}

variable "alarm_email" {
  description = "Email address for alarm notifications. Leave empty to skip. AWS sends a confirmation email first."
  type        = string
  default     = ""
}

variable "cpu_alarm_percent" {
  description = "Alarm when average service CPU stays above this."
  type        = number
  default     = 80
}

variable "memory_alarm_percent" {
  description = "Alarm when average service memory stays above this."
  type        = number
  default     = 80
}

variable "target_5xx_alarm_count" {
  description = "Alarm when the app returns more than this many 5xx responses in 5 minutes."
  type        = number
  default     = 10
}

variable "p95_latency_alarm_seconds" {
  description = "Alarm when p95 response time stays above this many seconds."
  type        = number
  default     = 1
}

variable "tags" {
  description = "Extra tags for all resources."
  type        = map(string)
  default     = {}
}
