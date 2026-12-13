variable "bucket_name" {
  description = "Globally unique name for the S3 bucket"
  type        = string
}

variable "environment" {
  description = "Deployment environment (staging, production, or cicd)"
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

variable "enable_website_hosting" {
  description = "Fallback S3 static website hosting when CloudFront is disabled"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}
