# A SEPARATE certificate from acm.tf's — that one is regional (ca-central-1,
# for the old ALB listener); this one must be in us-east-1 specifically,
# which is a hard CloudFront requirement regardless of where the site's
# origins actually run. Same manual-validation flow as acm.tf: this domain's
# DNS lives in Cloudflare, not Route53, so Terraform can't create the
# validation records itself — apply this file, add the printed CNAMEs in
# Cloudflare as DNS-only (grey cloud), wait for propagation, apply again.

resource "aws_acm_certificate" "cloudfront" {
  provider = aws.us_east_1

  domain_name               = var.domain_name
  subject_alternative_names = ["www.${var.domain_name}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(local.tags, { Name = "${local.name_prefix}-cloudfront-cert" })
}

output "cloudfront_acm_validation_records" {
  value = [
    for dvo in aws_acm_certificate.cloudfront.domain_validation_options : {
      name  = dvo.resource_record_name
      type  = dvo.resource_record_type
      value = dvo.resource_record_value
    }
  ]
}

resource "aws_acm_certificate_validation" "cloudfront" {
  provider        = aws.us_east_1
  certificate_arn = aws_acm_certificate.cloudfront.arn
  # No validation_record_fqdns, same reason as acm.tf: Cloudflare records are
  # added out-of-band. Terraform just polls ACM until it reports ISSUED.
}
