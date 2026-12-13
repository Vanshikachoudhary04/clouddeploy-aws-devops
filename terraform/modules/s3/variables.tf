variable "bucket_name" {
  description = "Globally unique name for the private S3 bucket"
  type        = string
}

variable "environment" {
  description = "Deployment environment (staging, production, or shared)"
  type        = string
}

variable "force_destroy" {
  description = "Allow Terraform to empty and delete the bucket on destroy"
  type        = bool
  default     = true
}

variable "noncurrent_version_retention_days" {
  description = "Days to retain old object versions before lifecycle expiration"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}
