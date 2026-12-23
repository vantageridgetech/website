aws_region  = "ca-central-1"
project     = "vrt-website"
environment = "prod"
owner       = "enoch"

vpc_cidr    = "10.60.0.0/16"
domain_name = "vantageridgetech.com"

github_repo   = "vantageridgetech/website"
desired_count = 1

container_image_tag = "824332a"

# Live Lambda image (bump this when deploying a new image)
lambda_image_tag = "lambda-20261223"
