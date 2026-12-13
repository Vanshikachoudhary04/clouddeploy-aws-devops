output "s3_bucket_name" {
  description = "Production S3 bucket name"
  value       = module.s3.bucket_id
}

output "s3_bucket_arn" {
  description = "Production S3 bucket ARN"
  value       = module.s3.bucket_arn
}

output "cloudfront_distribution_id" {
  description = "Production CloudFront distribution ID"
  value       = var.enable_cloudfront ? module.cloudfront[0].distribution_id : ""
}

output "cloudfront_distribution_arn" {
  description = "Production CloudFront distribution ARN"
  value       = var.enable_cloudfront ? module.cloudfront[0].distribution_arn : ""
}

output "cloudfront_url" {
  description = "Live Production website URL"
  value       = var.enable_cloudfront ? "https://${module.cloudfront[0].distribution_domain_name}" : "http://${module.s3.website_endpoint}"
}

output "oac_id" {
  description = "Production CloudFront Origin Access Control ID"
  value       = var.enable_cloudfront ? module.cloudfront[0].oac_id : ""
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
