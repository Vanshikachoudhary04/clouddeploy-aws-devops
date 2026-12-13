terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  backend "s3" {
    key          = "itcloud/pipeline/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "cicd"
      ManagedBy   = "Terraform"
      Owner       = var.owner
    }
  }
}

data "aws_caller_identity" "current" {}

data "terraform_remote_state" "staging" {
  backend = "s3"
  config = {
    bucket = var.tfstate_bucket_name
    key    = "itcloud/staging/terraform.tfstate"
    region = var.aws_region
  }
}

data "terraform_remote_state" "production" {
  backend = "s3"
  config = {
    bucket = var.tfstate_bucket_name
    key    = "itcloud/production/terraform.tfstate"
    region = var.aws_region
  }
}

locals {
  account_id              = data.aws_caller_identity.current.account_id
  artifact_bucket_name    = "${var.project_name}-artifacts-${local.account_id}-${var.aws_region}"
  build_project_name      = "${var.project_name}-build-and-test"
  staging_project_name    = "${var.project_name}-deploy-staging"
  production_project_name = "${var.project_name}-deploy-production"

  codebuild_project_arns = [
    "arn:aws:codebuild:${var.aws_region}:${local.account_id}:project/${local.build_project_name}",
    "arn:aws:codebuild:${var.aws_region}:${local.account_id}:project/${local.staging_project_name}",
    "arn:aws:codebuild:${var.aws_region}:${local.account_id}:project/${local.production_project_name}"
  ]

  common_tags = {
    Project     = var.project_name
    Environment = "cicd"
    Owner       = var.owner
  }
}

module "artifact_bucket" {
  source = "../modules/s3"

  bucket_name   = local.artifact_bucket_name
  environment   = "cicd"
  force_destroy = true
  tags          = local.common_tags
}

resource "aws_codestarconnections_connection" "github" {
  name          = "${var.project_name}-github"
  provider_type = "GitHub"
  tags          = local.common_tags
}

resource "aws_sns_topic" "approval" {
  count             = var.approval_email != "" ? 1 : 0
  name              = "${var.project_name}-pipeline-approval"
  kms_master_key_id = "alias/aws/sns"
  tags              = local.common_tags
}

resource "aws_sns_topic_subscription" "approval_email" {
  count     = var.approval_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.approval[0].arn
  protocol  = "email"
  endpoint  = var.approval_email
}

module "iam" {
  source = "../modules/iam"

  project_name                  = var.project_name
  artifact_bucket_arn           = module.artifact_bucket.bucket_arn
  codestar_connection_arn       = aws_codestarconnections_connection.github.arn
  codebuild_project_arns        = local.codebuild_project_arns
  staging_bucket_arn            = data.terraform_remote_state.staging.outputs.s3_bucket_arn
  staging_distribution_arn      = data.terraform_remote_state.staging.outputs.cloudfront_distribution_arn
  production_bucket_arn         = data.terraform_remote_state.production.outputs.s3_bucket_arn
  production_distribution_arn   = data.terraform_remote_state.production.outputs.cloudfront_distribution_arn
  approval_sns_topic_arn        = var.approval_email != "" ? aws_sns_topic.approval[0].arn : ""
  enable_codepipeline_s3_deploy = !var.enable_codebuild
  tags                          = local.common_tags
}

resource "aws_codebuild_project" "build_and_test" {
  name          = local.build_project_name
  description   = "Runs npm audit, secret scan, Checkov IaC scan, website tests, and HTML/CSS/JS minification"
  build_timeout = 15
  service_role  = module.iam.codebuild_build_role_arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = "BUILD_GENERAL1_SMALL"
    image           = "aws/codebuild/standard:7.0"
    type            = "LINUX_CONTAINER"
    privileged_mode = false
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yml"
  }

  tags = local.common_tags
}

resource "aws_codebuild_project" "deploy_staging" {
  name          = local.staging_project_name
  description   = "Deploys minified artifact to Staging S3 and invalidates Staging CloudFront"
  build_timeout = 15
  service_role  = module.iam.staging_deploy_role_arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = "BUILD_GENERAL1_SMALL"
    image           = "aws/codebuild/standard:7.0"
    type            = "LINUX_CONTAINER"
    privileged_mode = false

    environment_variable {
      name  = "TARGET_ENV"
      value = "staging"
    }

    environment_variable {
      name  = "SSM_PARAM_PREFIX"
      value = "/${var.project_name}/staging"
    }

    environment_variable {
      name  = "TARGET_BUCKET"
      value = data.terraform_remote_state.staging.outputs.s3_bucket_name
    }

    environment_variable {
      name  = "DISTRIBUTION_ID"
      value = data.terraform_remote_state.staging.outputs.cloudfront_distribution_id != "" ? data.terraform_remote_state.staging.outputs.cloudfront_distribution_id : "NONE"
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec-deploy.yml"
  }

  tags = local.common_tags
}

resource "aws_codebuild_project" "deploy_production" {
  name          = local.production_project_name
  description   = "Deploys minified artifact to Production S3 and invalidates Production CloudFront"
  build_timeout = 15
  service_role  = module.iam.production_deploy_role_arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = "BUILD_GENERAL1_SMALL"
    image           = "aws/codebuild/standard:7.0"
    type            = "LINUX_CONTAINER"
    privileged_mode = false

    environment_variable {
      name  = "TARGET_ENV"
      value = "production"
    }

    environment_variable {
      name  = "SSM_PARAM_PREFIX"
      value = "/${var.project_name}/production"
    }

    environment_variable {
      name  = "TARGET_BUCKET"
      value = data.terraform_remote_state.production.outputs.s3_bucket_name
    }

    environment_variable {
      name  = "DISTRIBUTION_ID"
      value = data.terraform_remote_state.production.outputs.cloudfront_distribution_id != "" ? data.terraform_remote_state.production.outputs.cloudfront_distribution_id : "NONE"
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec-deploy.yml"
  }

  tags = local.common_tags
}

resource "aws_codepipeline" "this" {
  name     = "${var.project_name}-pipeline"
  role_arn = module.iam.codepipeline_role_arn

  artifact_store {
    location = module.artifact_bucket.bucket_id
    type     = "S3"
  }

  stage {
    name = "Source"

    action {
      name             = "GitHubSource"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["SourceArtifact"]

      configuration = {
        ConnectionArn        = aws_codestarconnections_connection.github.arn
        FullRepositoryId     = var.github_repo
        BranchName           = var.enable_codebuild ? var.github_branch : "release"
        DetectChanges        = "true"
        OutputArtifactFormat = "CODE_ZIP"
      }
    }
  }

  dynamic "stage" {
    for_each = var.enable_codebuild ? [1] : []
    content {
      name = "BuildAndTest"

      action {
        name             = "SecurityTestAndMinify"
        category         = "Build"
        owner            = "AWS"
        provider         = "CodeBuild"
        version          = "1"
        input_artifacts  = ["SourceArtifact"]
        output_artifacts = ["BuildArtifact"]

        configuration = {
          ProjectName = aws_codebuild_project.build_and_test.name
        }
      }
    }
  }

  stage {
    name = "DeployStaging"

    dynamic "action" {
      for_each = var.enable_codebuild ? [1] : []
      content {
        name            = "DeployToStagingS3AndCloudFront"
        category        = "Build"
        owner           = "AWS"
        provider        = "CodeBuild"
        version         = "1"
        input_artifacts = ["SourceArtifact", "BuildArtifact"]

        configuration = {
          ProjectName   = aws_codebuild_project.deploy_staging.name
          PrimarySource = "SourceArtifact"
        }
      }
    }

    dynamic "action" {
      for_each = var.enable_codebuild ? [] : [1]
      content {
        name            = "DeployToStagingS3"
        category        = "Deploy"
        owner           = "AWS"
        provider        = "S3"
        version         = "1"
        input_artifacts = ["SourceArtifact"]

        configuration = {
          BucketName = data.terraform_remote_state.staging.outputs.s3_bucket_name
          Extract    = "true"
        }
      }
    }
  }

  stage {
    name = "ManualApproval"

    action {
      name     = "ApproveProductionRelease"
      category = "Approval"
      owner    = "AWS"
      provider = "Manual"
      version  = "1"

      configuration = merge(
        {
          CustomData         = "Inspect Staging CloudFront URL before approving Production release."
          ExternalEntityLink = data.terraform_remote_state.staging.outputs.cloudfront_url
        },
        var.approval_email != "" ? {
          NotificationArn = aws_sns_topic.approval[0].arn
        } : {}
      )
    }
  }

  stage {
    name = "DeployProduction"

    dynamic "action" {
      for_each = var.enable_codebuild ? [1] : []
      content {
        name            = "DeployToProductionS3AndCloudFront"
        category        = "Build"
        owner           = "AWS"
        provider        = "CodeBuild"
        version         = "1"
        input_artifacts = ["SourceArtifact", "BuildArtifact"]

        configuration = {
          ProjectName   = aws_codebuild_project.deploy_production.name
          PrimarySource = "SourceArtifact"
        }
      }
    }

    dynamic "action" {
      for_each = var.enable_codebuild ? [] : [1]
      content {
        name            = "DeployToProductionS3"
        category        = "Deploy"
        owner           = "AWS"
        provider        = "S3"
        version         = "1"
        input_artifacts = ["SourceArtifact"]

        configuration = {
          BucketName = data.terraform_remote_state.production.outputs.s3_bucket_name
          Extract    = "true"
        }
      }
    }
  }

  tags = local.common_tags
}
