locals {
  tags = {
    Project     = var.project
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "Terraform"
  }

  name_prefix = "${var.project}-${var.environment}"
}

module "network" {
  source      = "../../modules/network"
  name_prefix = local.name_prefix
  vpc_cidr    = var.vpc_cidr
  tags        = local.tags
}

module "ecr" {
  source      = "../../modules/ecr"
  name_prefix = local.name_prefix
  tags        = local.tags
}

module "iam" {
  source      = "../../modules/iam"
  name_prefix = local.name_prefix
  tags        = local.tags
}

# The ECS Fargate + ALB + WAF stack (module "ecs_lite") and its ALB access-
# log bucket were decommissioned 2026-10-09, after DNS was cut over to
# Lambda + CloudFront below and the new path was verified working end to
# end — see 03-company/DECISIONS.md for the full history (why Lambda, the
# real bugs hit getting it working, and this teardown). `module.network` and
# `module.iam` are now unused by anything in this file (only ecs_lite ever
# consumed their outputs) but left declared — a VPC/subnets/IAM roles with
# nothing attached cost nothing, so removing them is optional later tidying,
# not part of this cost cut.
module "lambda_site" {
  source      = "../../modules/lambda-site"
  name_prefix = local.name_prefix
  tags        = local.tags

  ecr_repository_url  = module.ecr.repository_url
  container_image_tag = var.lambda_image_tag

  environment_variables = {
    SERVICE_NAME           = "vantageridgetech-website"
    APP_ENV                = "production"
    ZEPTOMAIL_API_URL      = "https://api.zeptomail.ca/v1.1/email"
    ZEPTOMAIL_SENDER_EMAIL = "hello@vantageridgetech.com"
    ZEPTOMAIL_SENDER_NAME  = "Vantage Ridge Technologies"
    CONTACT_RECIPIENT_EMAIL = "hello@vantageridgetech.com"
    CHAT_MODEL              = "claude-sonnet-5"
    CHAT_MAX_TOKENS         = "500"
  }

  secret_key_ssm_name        = data.aws_ssm_parameter.secret_key.name
  anthropic_api_key_ssm_name = data.aws_ssm_parameter.anthropic_api_key.name
  zeptomail_api_key_ssm_name = data.aws_ssm_parameter.zeptomail_api_key.name

  ssm_parameter_arns = [
    data.aws_ssm_parameter.secret_key.arn,
    data.aws_ssm_parameter.anthropic_api_key.arn,
    data.aws_ssm_parameter.zeptomail_api_key.arn,
  ]
}
