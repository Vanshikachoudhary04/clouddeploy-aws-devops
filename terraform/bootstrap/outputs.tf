output "tfstate_bucket_name" {
  description = "Name of the S3 bucket created to store Terraform remote state"
  value       = aws_s3_bucket.tfstate.id
}

output "tfstate_bucket_arn" {
  description = "ARN of the Terraform remote state S3 bucket"
  value       = aws_s3_bucket.tfstate.arn
}

output "aws_region" {
  description = "AWS region of the remote state bucket"
  value       = var.aws_region
}
