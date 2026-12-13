terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.80"
    }
  }

  backend "s3" {
    key          = "itcloud/staging/terraform.tfstate"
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
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = var.owner
    }
  }
}

# CloudFront global metrics, alarms, SNS, and ACM certificates live in us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = var.owner
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  bucket_name = "${var.project_name}-${var.environment}-web-${data.aws_caller_identity.current.account_id}"
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    Owner       = var.owner
  }
}

module "s3" {
  source = "../../modules/s3"

  bucket_name            = local.bucket_name
  environment            = var.environment
  force_destroy          = true
  enable_website_hosting = !var.enable_cloudfront
  tags                   = local.common_tags
}

module "cloudfront" {
  count  = var.enable_cloudfront ? 1 : 0
  source = "../../modules/cloudfront"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  project_name                   = var.project_name
  environment                    = var.environment
  s3_bucket_id                   = module.s3.bucket_id
  s3_bucket_arn                  = module.s3.bucket_arn
  s3_bucket_regional_domain_name = module.s3.bucket_regional_domain_name
  price_class                    = var.price_class
  use_custom_domain              = var.use_custom_domain
  domain_name                    = var.domain_name
  acm_certificate_arn            = var.acm_certificate_arn
  enable_additional_metrics      = var.enable_additional_metrics
  tags                           = local.common_tags
}

module "monitoring" {
  source = "../../modules/monitoring"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  project_name        = var.project_name
  environment         = var.environment
  aws_region          = var.aws_region
  distribution_id     = var.enable_cloudfront ? module.cloudfront[0].distribution_id : ""
  s3_bucket_id        = module.s3.bucket_id
  alert_email         = var.alert_email
  error_4xx_threshold = var.error_4xx_threshold
  error_5xx_threshold = var.error_5xx_threshold
  tags                = local.common_tags
}

resource "aws_ssm_parameter" "s3_bucket_name" {
  name        = "/${var.project_name}/${var.environment}/s3_bucket_name"
  description = "S3 bucket name for ${var.environment}"
  type        = "String"
  value       = module.s3.bucket_id
}

resource "aws_ssm_parameter" "cloudfront_distribution_id" {
  name        = "/${var.project_name}/${var.environment}/cloudfront_distribution_id"
  description = "CloudFront distribution ID for ${var.environment} (NONE if skipped)"
  type        = "String"
  value       = var.enable_cloudfront ? module.cloudfront[0].distribution_id : "NONE"
}
