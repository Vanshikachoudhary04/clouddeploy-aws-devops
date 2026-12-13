output "codepipeline_name" {
  description = "Name of the AWS CodePipeline"
  value       = aws_codepipeline.this.name
}

output "codestar_connection_arn" {
  description = "ARN of the GitHub CodeConnections connection (authorize in AWS Console if PENDING)"
  value       = aws_codestarconnections_connection.github.arn
}

output "codestar_connection_status" {
  description = "Current status of the GitHub CodeConnections connection"
  value       = aws_codestarconnections_connection.github.connection_status
}

output "artifact_bucket_name" {
  description = "Private S3 bucket storing versioned CodePipeline artifacts"
  value       = module.artifact_bucket.bucket_id
}

output "staging_url" {
  description = "Staging CloudFront HTTPS URL"
  value       = data.terraform_remote_state.staging.outputs.cloudfront_url
}

output "production_url" {
  description = "Production CloudFront HTTPS URL"
  value       = data.terraform_remote_state.production.outputs.cloudfront_url
}
