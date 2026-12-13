output "distribution_id" {
  description = "CloudFront distribution ID"
  value       = aws_cloudfront_distribution.this.id
}

output "distribution_arn" {
  description = "CloudFront distribution ARN"
  value       = aws_cloudfront_distribution.this.arn
}

output "distribution_domain_name" {
  description = "CloudFront HTTPS domain name"
  value       = aws_cloudfront_distribution.this.domain_name
}

output "oac_id" {
  description = "Origin Access Control ID"
  value       = aws_cloudfront_origin_access_control.this.id
}

output "acm_certificate_arn" {
  description = "ACM certificate ARN if custom domain certificate was created"
  value       = length(aws_acm_certificate.this) > 0 ? aws_acm_certificate.this[0].arn : var.acm_certificate_arn
}
