# Replaces ecs-lite + its ALB for serving the site — same container image
# (via docker/Dockerfile.lambda, the AWS Lambda Web Adapter build), run on
# Lambda behind a Function URL instead of ECS Fargate behind an ALB. No VPC
# attachment: the app only calls public HTTPS APIs (Anthropic, ZeptoMail) and
# SSM, none of which need to be reached from inside a VPC — so this adds no
# NAT gateway, no ENIs, no public IPv4 address charges. See decision in
# 03-company/DECISIONS.md (cost cut, 2026-10-09).

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_exec" {
  name               = "${var.name_prefix}-lambda-exec"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json

  tags = merge(var.tags, { Name = "${var.name_prefix}-lambda-exec" })
}

resource "aws_iam_role_policy_attachment" "lambda_basic_exec" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Same scope/shape as ecs-lite's `ssm_read` policy (infra/modules/iam) — the
# app's own IAM identity fetches the 3 real secrets from SSM directly
# (app/config.py), since Lambda has no native "secrets block" the way an ECS
# task definition does.
data "aws_iam_policy_document" "ssm_read" {
  statement {
    effect    = "Allow"
    actions   = ["ssm:GetParameter"]
    resources = var.ssm_parameter_arns
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = ["*"] # AWS-managed alias/aws/ssm key — permission is IAM-delegated, no per-key ARN needed
  }
}

resource "aws_iam_role_policy" "lambda_ssm_read" {
  name   = "${var.name_prefix}-lambda-ssm-read"
  role   = aws_iam_role.lambda_exec.id
  policy = data.aws_iam_policy_document.ssm_read.json
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.name_prefix}-site"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, { Name = "${var.name_prefix}-lambda-logs" })
}

resource "aws_lambda_function" "app" {
  function_name = "${var.name_prefix}-site"
  role          = aws_iam_role.lambda_exec.arn

  package_type = "Image"
  image_uri    = "${var.ecr_repository_url}:${var.container_image_tag}"
  # x86_64, not arm64: keeps the existing CI build step unchanged (no
  # cross-arch buildx needed). Worth revisiting later — arm64 is ~20% cheaper
  # per ms — but moot for now: at this traffic the whole function already
  # runs inside Lambda's permanent free tier (1M requests + 400,000 GB-s/mo).
  architectures = ["x86_64"]

  memory_size = var.memory_size
  timeout     = var.timeout

  environment {
    variables = merge(var.environment_variables, {
      SECRET_KEY_SSM_NAME         = var.secret_key_ssm_name
      ANTHROPIC_API_KEY_SSM_NAME  = var.anthropic_api_key_ssm_name
      ZEPTOMAIL_API_KEY_SSM_NAME  = var.zeptomail_api_key_ssm_name
    })
  }

  depends_on = [aws_cloudwatch_log_group.lambda, aws_iam_role_policy.lambda_ssm_read]

  tags = merge(var.tags, { Name = "${var.name_prefix}-site" })
}

# AWS_IAM, not NONE: the Function URL is only reachable via a SigV4-signed
# request. CloudFront's Origin Access Control signs the request to it; a
# direct unauthenticated request to the Function URL's own domain is
# rejected, so the site can't be reached by going around CloudFront.
resource "aws_lambda_function_url" "app" {
  function_name      = aws_lambda_function.app.function_name
  authorization_type = "AWS_IAM"

  invoke_mode = "BUFFERED"
}
