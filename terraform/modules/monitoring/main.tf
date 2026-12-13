terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.us_east_1]
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  has_cloudfront = var.distribution_id != ""
}

resource "aws_sns_topic" "alerts" {
  provider          = aws.us_east_1
  name              = "${var.project_name}-${var.environment}-alerts"
  kms_master_key_id = "alias/aws/sns"

  tags = merge(
    var.tags,
    {
      Name        = "${var.project_name}-${var.environment}-alerts"
      Environment = var.environment
    }
  )
}

data "aws_iam_policy_document" "sns_topic_policy" {
  statement {
    sid     = "AllowCloudWatchAlarmsPublish"
    effect  = "Allow"
    actions = ["SNS:Publish"]

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    resources = [aws_sns_topic.alerts.arn]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_sns_topic_policy" "alerts" {
  provider = aws.us_east_1
  arn      = aws_sns_topic.alerts.arn
  policy   = data.aws_iam_policy_document.sns_topic_policy.json
}

resource "aws_sns_topic_subscription" "email" {
  provider  = aws.us_east_1
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "cloudfront_4xx_high" {
  count               = local.has_cloudfront ? 1 : 0
  provider            = aws.us_east_1
  alarm_name          = "${var.project_name}-${var.environment}-cf-4xx-high"
  alarm_description   = "Triggers when CloudFront 4xx error rate exceeds ${var.error_4xx_threshold}% in ${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "4xxErrorRate"
  namespace           = "AWS/CloudFront"
  period              = 60
  statistic           = "Average"
  threshold           = var.error_4xx_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    DistributionId = var.distribution_id
    Region         = "Global"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
  tags          = var.tags
}

resource "aws_cloudwatch_metric_alarm" "cloudfront_5xx_high" {
  count               = local.has_cloudfront ? 1 : 0
  provider            = aws.us_east_1
  alarm_name          = "${var.project_name}-${var.environment}-cf-5xx-high"
  alarm_description   = "Triggers when CloudFront 5xx error rate exceeds ${var.error_5xx_threshold}% in ${var.environment}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "5xxErrorRate"
  namespace           = "AWS/CloudFront"
  period              = 60
  statistic           = "Average"
  threshold           = var.error_5xx_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    DistributionId = var.distribution_id
    Region         = "Global"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
  tags          = var.tags
}

resource "aws_cloudwatch_metric_alarm" "cloudfront_cache_hit_low" {
  count               = local.has_cloudfront ? 1 : 0
  provider            = aws.us_east_1
  alarm_name          = "${var.project_name}-${var.environment}-cf-cache-hit-low"
  alarm_description   = "Triggers when CloudFront CacheHitRate drops below ${var.cache_hit_min_threshold}% in ${var.environment}"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CacheHitRate"
  namespace           = "AWS/CloudFront"
  period              = 300
  statistic           = "Average"
  threshold           = var.cache_hit_min_threshold
  treat_missing_data  = "notBreaching"

  dimensions = {
    DistributionId = var.distribution_id
    Region         = "Global"
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
  tags          = var.tags
}

# Active whenever CloudFront is skipped so CloudWatch + SNS alerting still works end-to-end in us-east-1
resource "aws_cloudwatch_metric_alarm" "website_health_check" {
  count               = local.has_cloudfront ? 0 : 1
  provider            = aws.us_east_1
  alarm_name          = "${var.project_name}-${var.environment}-website-health-check"
  alarm_description   = "Custom availability health check alarm with SNS email notification for ${var.environment}"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "WebsiteHealthCheck"
  namespace           = "CloudDeploy/Health"
  period              = 60
  statistic           = "Minimum"
  threshold           = 1
  treat_missing_data  = "notBreaching"

  dimensions = {
    Environment = var.environment
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
  tags          = var.tags
}

resource "aws_cloudwatch_dashboard" "this" {
  provider       = aws.us_east_1
  dashboard_name = "${var.project_name}-${var.environment}-dashboard"

  dashboard_body = jsonencode({
    widgets = local.has_cloudfront ? [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "CloudFront Requests (${var.environment})"
          region = "us-east-1"
          stat   = "Sum"
          period = 60
          metrics = [
            ["AWS/CloudFront", "Requests", "DistributionId", var.distribution_id, "Region", "Global"]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "CloudFront 4xx & 5xx Error Rate % (${var.environment})"
          region = "us-east-1"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/CloudFront", "4xxErrorRate", "DistributionId", var.distribution_id, "Region", "Global"],
            ["AWS/CloudFront", "5xxErrorRate", "DistributionId", var.distribution_id, "Region", "Global"]
          ]
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          title  = "CloudFront Cache Hit Rate % (${var.environment})"
          region = "us-east-1"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/CloudFront", "CacheHitRate", "DistributionId", var.distribution_id, "Region", "Global"]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          title  = "S3 Bucket Storage & Object Count (${var.environment})"
          region = var.aws_region
          stat   = "Average"
          period = 86400
          metrics = [
            ["AWS/S3", "BucketSizeBytes", "BucketName", var.s3_bucket_id, "StorageType", "StandardStorage"],
            ["AWS/S3", "NumberOfObjects", "BucketName", var.s3_bucket_id, "StorageType", "AllStorageTypes"]
          ]
        }
      }
      ] : [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "S3 Bucket Storage & Object Count (${var.environment})"
          region = var.aws_region
          stat   = "Average"
          period = 86400
          metrics = [
            ["AWS/S3", "BucketSizeBytes", "BucketName", var.s3_bucket_id, "StorageType", "StandardStorage"],
            ["AWS/S3", "NumberOfObjects", "BucketName", var.s3_bucket_id, "StorageType", "AllStorageTypes"]
          ]
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title  = "CodeBuild Pipeline Builds (${var.project_name})"
          region = var.aws_region
          stat   = "Sum"
          period = 300
          metrics = [
            ["AWS/CodeBuild", "SucceededBuilds", "ProjectName", "${var.project_name}-build-and-test"],
            ["AWS/CodeBuild", "FailedBuilds", "ProjectName", "${var.project_name}-build-and-test"]
          ]
        }
      }
    ]
  })
}
