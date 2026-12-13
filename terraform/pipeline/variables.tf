variable "aws_region" {
  description = "AWS region for CodePipeline, CodeBuild, and remote state bucket"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project prefix"
  type        = string
  default     = "clouddeploy"
}

variable "owner" {
  description = "Owner tag for resource tracking"
  type        = string
  default     = "BTech-IT-Student"
}

variable "tfstate_bucket_name" {
  description = "Name of the S3 remote state bucket created by terraform/bootstrap"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository in owner/repo format (e.g., vansh/clouddeploy-aws-devops)"
  type        = string
}

variable "github_branch" {
  description = "Git branch that triggers the pipeline"
  type        = string
  default     = "main"
}

variable "approval_email" {
  description = "Optional email address to notify when Manual Approval is pending"
  type        = string
  default     = ""
}

variable "enable_codebuild" {
  description = "Use AWS CodeBuild stages (set false if account CodeBuild concurrency quota is 0; falls back to GitHub Actions CI + native CodePipeline S3 deploy)"
  type        = bool
  default     = true
}
