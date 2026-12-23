# Replaces the ALB as the public front door. Terminates TLS, serves the
# custom domain, and is the ONLY way into the Lambda function — the Function
# URL itself requires a SigV4-signed request (AWS_IAM auth in the lambda-site
# module), which only this distribution's Origin Access Control can produce.
# PriceClass_100 (North America + Europe only) is the cheapest tier and the
# site has no reason to optimize edge latency outside those regions.

resource "aws_cloudfront_origin_access_control" "lambda" {
  name                              = "${local.name_prefix}-lambda-oac"
  origin_access_control_origin_type = "lambda"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "${local.name_prefix} — Lambda origin, no ALB"
  price_class         = "PriceClass_100"
  aliases             = [var.domain_name, "www.${var.domain_name}"]
  default_root_object = ""

  origin {
    origin_id                = "lambda-function-url"
    domain_name               = module.lambda_site.function_url_domain
    origin_access_control_id = aws_cloudfront_origin_access_control.lambda.id

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "lambda-function-url"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods         = ["GET", "HEAD"]

    # The app is dynamic end-to-end (session cookies on every page, two live
    # POST APIs) — caching is off by default (CACHING_DISABLED) rather than
    # risking a stale or cross-visitor-cached response. Static assets could
    # get a separate, cached behavior later if it's worth the complexity.
    cache_policy_id          = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad" # AWS managed: CachingDisabled
    origin_request_policy_id = "b689b0a8-53d0-40ab-baf2-68738e2966ac" # AWS managed: AllViewerExceptHostHeader
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.cloudfront.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = merge(local.tags, { Name = "${local.name_prefix}-cloudfront" })
}

# Grants CloudFront permission to invoke the function, but only requests
# coming from THIS distribution specifically (SourceArn condition) — without
# this, OAC's signed requests still wouldn't be authorized to actually call
# the function. Added here (not inside the lambda-site module) since it
# needs the distribution's ARN, which only exists at this level.
resource "aws_lambda_permission" "cloudfront_invoke" {
  statement_id  = "AllowCloudFrontInvoke"
  action        = "lambda:InvokeFunctionUrl"
  function_name = module.lambda_site.function_name
  principal     = "cloudfront.amazonaws.com"
  # Without this, the permission silently doesn't apply to Function URL
  # invocations at all (confirmed the hard way: the policy looked textually
  # correct — right action, principal, SourceArn — and CloudFront still got
  # 403'd by Lambda until this was added).
  function_url_auth_type = "AWS_IAM"
  source_arn    = aws_cloudfront_distribution.site.arn
}

# AWS's own OAC-for-Lambda-Function-URL doc shows this SECOND permission as a
# separate statement alongside the one above (plain lambda:InvokeFunction, not
# ...FunctionUrl) — confirmed the hard way that the first permission alone
# still 403s; the Function URL invocation path needs both.
resource "aws_lambda_permission" "cloudfront_invoke_function" {
  statement_id  = "AllowCloudFrontServicePrincipalInvokeFunction"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda_site.function_name
  principal     = "cloudfront.amazonaws.com"
  source_arn    = aws_cloudfront_distribution.site.arn
}

output "cloudfront_domain_name" {
  value = aws_cloudfront_distribution.site.domain_name
}
