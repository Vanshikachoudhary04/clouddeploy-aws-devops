variable "project_name" {
  description = "Project prefix for IAM roles and policies"
  type        = string
}

variable "artifact_bucket_arn" {
  description = "ARN of the CodePipeline S3 artifact bucket"
  type        = string
}

variable "codestar_connection_arn" {
  description = "ARN of the AWS CodeConnections GitHub connection"
  type        = string
}

variable "codebuild_project_arns" {
  description = "List of CodeBuild project ARNs CodePipeline is permitted to trigger"
  type        = list(string)
}

variable "staging_bucket_arn" {
  description = "ARN of the Staging website S3 bucket"
  type        = string
}

variable "staging_distribution_arn" {
  description = "ARN of the Staging CloudFront distribution"
  type        = string
}

variable "production_bucket_arn" {
  description = "ARN of the Production website S3 bucket"
  type        = string
}

variable "production_distribution_arn" {
  description = "ARN of the Production CloudFront distribution"
  type        = string
}

variable "approval_sns_topic_arn" {
  description = "Optional SNS topic ARN for Manual Approval notifications"
  type        = string
  default     = ""
}

variable "enable_codepipeline_s3_deploy" {
  description = "Grant CodePipeline direct S3 deploy permissions when CodeBuild concurrency is 0"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}
