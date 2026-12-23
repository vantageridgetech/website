variable "aws_region" {
  type    = string
  default = "ca-central-1"
}

variable "project" {
  type    = string
  default = "vantageridgetech-website"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "owner" {
  type    = string
  default = "enoch"
}

variable "vpc_cidr" {
  type    = string
  default = "10.60.0.0/16"
}

variable "domain_name" {
  type    = string
  default = "vantageridgetech.com"
}

variable "container_image_tag" {
  type    = string
  default = "bootstrap"
}

# Built from docker/Dockerfile.lambda (Lambda Web Adapter), pushed to the same
# ECR repo as the ECS image under a distinct tag — not var.container_image_tag,
# since that's a different Dockerfile/build entirely, not just a new version
# of the same one.
variable "lambda_image_tag" {
  type    = string
  default = "lambda-bootstrap"
}

variable "github_repo" {
  description = "GitHub repo allowed to assume the deploy role, as org/repo"
  type        = string
  default     = "vantageridgetech/website"
}

variable "desired_count" {
  type    = number
  default = 1
}
