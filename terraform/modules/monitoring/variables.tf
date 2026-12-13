variable "project_name" {
  description = "Project prefix for CloudWatch and SNS resources"
  type        = string
}

variable "environment" {
  description = "Environment name (staging or production)"
  type        = string
}

variable "aws_region" {
  description = "AWS region where the S3 bucket resides"
  type        = string
}

variable "distribution_id" {
  description = "CloudFront distribution ID to monitor"
  type        = string
}

variable "s3_bucket_id" {
  description = "S3 bucket name to monitor"
  type        = string
}

variable "alert_email" {
  description = "Email address for SNS CloudWatch alarm notifications"
  type        = string
}

variable "error_4xx_threshold" {
  description = "CloudFront 4xxErrorRate percentage threshold to trigger alarm"
  type        = number
  default     = 5
}

variable "error_5xx_threshold" {
  description = "CloudFront 5xxErrorRate percentage threshold to trigger alarm"
  type        = number
  default     = 1
}

variable "cache_hit_min_threshold" {
  description = "Minimum expected CloudFront CacheHitRate percentage"
  type        = number
  default     = 50
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}
