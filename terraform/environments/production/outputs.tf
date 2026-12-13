output "s3_bucket_name" {
  description = "Private Production S3 bucket name"
  value       = module.s3.bucket_id
}

output "s3_bucket_arn" {
  description = "Private Production S3 bucket ARN"
  value       = module.s3.bucket_arn
}

output "cloudfront_distribution_id" {
  description = "Production CloudFront distribution ID"
  value       = module.cloudfront.distribution_id
}

output "cloudfront_distribution_arn" {
  description = "Production CloudFront distribution ARN"
  value       = module.cloudfront.distribution_arn
}

output "cloudfront_url" {
  description = "Live HTTPS Production URL"
  value       = "https://${module.cloudfront.distribution_domain_name}"
}

output "oac_id" {
  description = "Production CloudFront Origin Access Control ID"
  value       = module.cloudfront.oac_id
}

output "cloudwatch_dashboard_name" {
  description = "Production CloudWatch Dashboard name (in us-east-1)"
  value       = module.monitoring.dashboard_name
}

output "sns_topic_arn" {
  description = "Production SNS alerts topic ARN (in us-east-1)"
  value       = module.monitoring.sns_topic_arn
}

output "alarm_names" {
  description = "Production CloudWatch alarm names"
  value       = module.monitoring.alarm_names
}
