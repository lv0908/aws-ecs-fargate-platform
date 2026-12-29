variable "name" {
  description = "Name of the ECR repository."
  type        = string
}

variable "keep_image_count" {
  description = "Number of tagged images to keep. Older ones are deleted."
  type        = number
  default     = 10
}

variable "force_delete" {
  description = "Allow terraform destroy to delete the repository even when it still holds images."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Extra tags for all resources."
  type        = map(string)
  default     = {}
}
