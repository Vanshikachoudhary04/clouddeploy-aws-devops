data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
}

# 1. CodePipeline Service Role (least-privilege)
data "aws_iam_policy_document" "codepipeline_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codepipeline.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "codepipeline" {
  name               = "${var.project_name}-codepipeline-role"
  assume_role_policy = data.aws_iam_policy_document.codepipeline_assume.json
  tags               = var.tags
}

data "aws_iam_policy_document" "codepipeline_policy" {
  statement {
    sid    = "ArtifactBucketAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:GetBucketVersioning",
      "s3:PutObjectAcl",
      "s3:PutObject"
    ]
    resources = [
      var.artifact_bucket_arn,
      "${var.artifact_bucket_arn}/*"
    ]
  }

  statement {
    sid       = "UseGitHubConnection"
    effect    = "Allow"
    actions   = ["codestar-connections:UseConnection"]
    resources = [var.codestar_connection_arn]
  }

  statement {
    sid    = "TriggerCodeBuildProjects"
    effect = "Allow"
    actions = [
      "codebuild:BatchGetBuilds",
      "codebuild:StartBuild"
    ]
    resources = var.codebuild_project_arns
  }

  dynamic "statement" {
    for_each = var.approval_sns_topic_arn != "" ? [1] : []
    content {
      sid       = "PublishApprovalNotification"
      effect    = "Allow"
      actions   = ["sns:Publish"]
      resources = [var.approval_sns_topic_arn]
    }
  }

  dynamic "statement" {
    for_each = var.enable_codepipeline_s3_deploy ? [1] : []
    content {
      sid    = "DirectS3DeployFallback"
      effect = "Allow"
      actions = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket"
      ]
      resources = [
        var.staging_bucket_arn,
        "${var.staging_bucket_arn}/*",
        var.production_bucket_arn,
        "${var.production_bucket_arn}/*"
      ]
    }
  }
}

resource "aws_iam_role_policy" "codepipeline" {
  name   = "${var.project_name}-codepipeline-policy"
  role   = aws_iam_role.codepipeline.id
  policy = data.aws_iam_policy_document.codepipeline_policy.json
}

# 2. CodeBuild Assume Role Policy (shared trust, distinct roles)
data "aws_iam_policy_document" "codebuild_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codebuild.amazonaws.com"]
    }
  }
}

# 2a. Build & Security Scan Role (NO website S3 or CloudFront write access)
resource "aws_iam_role" "codebuild_build" {
  name               = "${var.project_name}-codebuild-build-role"
  assume_role_policy = data.aws_iam_policy_document.codebuild_assume.json
  tags               = var.tags
}

data "aws_iam_policy_document" "codebuild_build_policy" {
  statement {
    sid    = "BuildLogsAccess"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-build-and-test",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-build-and-test:*"
    ]
  }

  statement {
    sid    = "ArtifactBucketReadWrite"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:GetBucketAcl",
      "s3:GetBucketLocation"
    ]
    resources = [
      var.artifact_bucket_arn,
      "${var.artifact_bucket_arn}/*"
    ]
  }
}

resource "aws_iam_role_policy" "codebuild_build" {
  name   = "${var.project_name}-codebuild-build-policy"
  role   = aws_iam_role.codebuild_build.id
  policy = data.aws_iam_policy_document.codebuild_build_policy.json
}

# 2b. Staging Deploy Role (scoped strictly to Staging S3 + Staging CloudFront)
resource "aws_iam_role" "staging_deploy" {
  name               = "${var.project_name}-staging-deploy-role"
  assume_role_policy = data.aws_iam_policy_document.codebuild_assume.json
  tags               = var.tags
}

data "aws_iam_policy_document" "staging_deploy_policy" {
  statement {
    sid    = "StagingDeployLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-deploy-staging",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-deploy-staging:*"
    ]
  }

  statement {
    sid    = "ReadPipelineArtifacts"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]
    resources = ["${var.artifact_bucket_arn}/*"]
  }

  statement {
    sid       = "ListStagingBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.staging_bucket_arn]
  }

  statement {
    sid    = "SyncStagingBucketObjects"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${var.staging_bucket_arn}/*"]
  }

  dynamic "statement" {
    for_each = var.staging_distribution_arn != "" ? [1] : []
    content {
      sid    = "InvalidateStagingCloudFront"
      effect = "Allow"
      actions = [
        "cloudfront:CreateInvalidation",
        "cloudfront:GetInvalidation"
      ]
      resources = [var.staging_distribution_arn]
    }
  }

  statement {
    sid       = "ReadStagingParameters"
    effect    = "Allow"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${local.region}:${local.account_id}:parameter/${var.project_name}/staging/*"]
  }
}

resource "aws_iam_role_policy" "staging_deploy" {
  name   = "${var.project_name}-staging-deploy-policy"
  role   = aws_iam_role.staging_deploy.id
  policy = data.aws_iam_policy_document.staging_deploy_policy.json
}

# 2c. Production Deploy Role (scoped strictly to Production S3 + Production CloudFront)
resource "aws_iam_role" "production_deploy" {
  name               = "${var.project_name}-production-deploy-role"
  assume_role_policy = data.aws_iam_policy_document.codebuild_assume.json
  tags               = var.tags
}

data "aws_iam_policy_document" "production_deploy_policy" {
  statement {
    sid    = "ProductionDeployLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = [
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-deploy-production",
      "arn:aws:logs:${local.region}:${local.account_id}:log-group:/aws/codebuild/${var.project_name}-deploy-production:*"
    ]
  }

  statement {
    sid    = "ReadPipelineArtifacts"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion"
    ]
    resources = ["${var.artifact_bucket_arn}/*"]
  }

  statement {
    sid       = "ListProductionBucket"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [var.production_bucket_arn]
  }

  statement {
    sid    = "SyncProductionBucketObjects"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${var.production_bucket_arn}/*"]
  }

  dynamic "statement" {
    for_each = var.production_distribution_arn != "" ? [1] : []
    content {
      sid    = "InvalidateProductionCloudFront"
      effect = "Allow"
      actions = [
        "cloudfront:CreateInvalidation",
        "cloudfront:GetInvalidation"
      ]
      resources = [var.production_distribution_arn]
    }
  }

  statement {
    sid       = "ReadProductionParameters"
    effect    = "Allow"
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${local.region}:${local.account_id}:parameter/${var.project_name}/production/*"]
  }
}

resource "aws_iam_role_policy" "production_deploy" {
  name   = "${var.project_name}-production-deploy-policy"
  role   = aws_iam_role.production_deploy.id
  policy = data.aws_iam_policy_document.production_deploy_policy.json
}
