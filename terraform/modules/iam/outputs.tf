output "codepipeline_role_arn" {
  description = "IAM Role ARN for AWS CodePipeline"
  value       = aws_iam_role.codepipeline.arn
}

output "codebuild_build_role_arn" {
  description = "IAM Role ARN for CodeBuild build, test, and security scan project"
  value       = aws_iam_role.codebuild_build.arn
}

output "staging_deploy_role_arn" {
  description = "Least-privilege IAM Role ARN restricted to Staging deployment"
  value       = aws_iam_role.staging_deploy.arn
}

output "production_deploy_role_arn" {
  description = "Least-privilege IAM Role ARN restricted to Production deployment"
  value       = aws_iam_role.production_deploy.arn
}
