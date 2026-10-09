provider "aws" {
  region = var.aws_region
}

# CloudFront requires its ACM certificate to exist in us-east-1 specifically,
# regardless of which region the distribution's origins live in — this alias
# is only ever used for that one certificate (see acm_cloudfront.tf).
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}
