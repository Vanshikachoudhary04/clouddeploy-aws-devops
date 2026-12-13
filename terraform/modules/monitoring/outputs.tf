output "sns_topic_arn" {
  description = "ARN of the SNS alerts topic in us-east-1"
  value       = aws_sns_topic.alerts.arn
}

output "dashboard_name" {
  description = "Name of the CloudWatch monitoring dashboard"
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "alarm_names" {
  description = "List of CloudWatch alarm names created for this environment"
  value = concat(
    aws_cloudwatch_metric_alarm.cloudfront_4xx_high[*].alarm_name,
    aws_cloudwatch_metric_alarm.cloudfront_5xx_high[*].alarm_name,
    aws_cloudwatch_metric_alarm.cloudfront_cache_hit_low[*].alarm_name,
    aws_cloudwatch_metric_alarm.website_health_check[*].alarm_name
  )
}
