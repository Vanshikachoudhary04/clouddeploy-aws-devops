variable "project_name" {
  description = "Project prefix for CloudFront resources"
  type        = string
}

variable "environment" {
  description = "Environment name (staging or production)"
  type        = string
}

variable "s3_bucket_id" {
  description = "ID of the private S3 origin bucket"
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the private S3 origin bucket"
  type        = string
}

variable "s3_bucket_regional_domain_name" {
  description = "Regional S3 REST domain name (not static website endpoint)"
  type        = string
}

variable "price_class" {
  description = "CloudFront price class (PriceClass_100 is most cost-effective)"
  type        = string
  default     = "PriceClass_100"
}

variable "use_custom_domain" {
  description = "Set true only if you own a custom domain and want ACM HTTPS"
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Optional custom domain name (e.g., it.college-demo.edu)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "Optional pre-issued us-east-1 ACM certificate ARN for the custom domain"
  type        = string
  default     = ""
}

variable "enable_additional_metrics" {
  description = "Enable CloudFront additional CloudWatch metrics (including CacheHitRate)"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Additional resource tags"
  type        = map(string)
  default     = {}
}
