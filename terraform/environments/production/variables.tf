variable "aws_region" {
  description = "Primary AWS region for S3 and SSM parameters"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project prefix"
  type        = string
  default     = "clouddeploy"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "owner" {
  description = "Student or team owner tag"
  type        = string
  default     = "BTech-IT-Student"
}

variable "alert_email" {
  description = "Email address to receive CloudWatch SNS alarm notifications"
  type        = string
}

variable "price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_100"
}

variable "use_custom_domain" {
  description = "Set true only if using a custom domain with ACM"
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Custom domain name (optional)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "Pre-issued us-east-1 ACM certificate ARN (optional)"
  type        = string
  default     = ""
}

variable "enable_additional_metrics" {
  description = "Enable CloudFront CacheHitRate metric subscription"
  type        = bool
  default     = true
}

variable "enable_cloudfront" {
  description = "Enable CloudFront + OAC (set false only if AWS account verification blocks CloudFront)"
  type        = bool
  default     = true
}

variable "error_4xx_threshold" {
  description = "4xx error percentage alarm threshold"
  type        = number
  default     = 3
}

variable "error_5xx_threshold" {
  description = "5xx error percentage alarm threshold"
  type        = number
  default     = 1
}
