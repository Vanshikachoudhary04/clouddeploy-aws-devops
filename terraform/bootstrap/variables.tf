variable "aws_region" {
  description = "AWS region for the Terraform remote state bucket"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short lowercase project prefix for naming AWS resources"
  type        = string
  default     = "clouddeploy"
}

variable "owner" {
  description = "Student or team owner tag for cost tracking"
  type        = string
  default     = "BTech-IT-Student"
}

variable "force_destroy" {
  description = "Allow terraform destroy to delete the state bucket even if versions remain (for student cleanup)"
  type        = bool
  default     = true
}
