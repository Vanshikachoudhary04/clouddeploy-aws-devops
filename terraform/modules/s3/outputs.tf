output "bucket_id" {
  description = "Name (ID) of the S3 bucket"
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.this.arn
}

output "bucket_regional_domain_name" {
  description = "Regional REST endpoint domain name for CloudFront OAC origin"
  value       = aws_s3_bucket.this.bucket_regional_domain_name
}

output "website_endpoint" {
  description = "S3 static website endpoint (populated when enable_website_hosting = true)"
  value       = var.enable_website_hosting ? aws_s3_bucket_website_configuration.this[0].website_endpoint : ""
}
