variable "name_prefix" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "ecr_repository_url" {
  type = string
}

variable "container_image_tag" {
  type = string
}

variable "memory_size" {
  type    = number
  default = 512
}

variable "timeout" {
  type    = number
  default = 15
}

variable "log_retention_days" {
  type    = number
  default = 14
}

# Plain, non-secret environment variables — same values currently passed to
# the ECS task definition's `container_environment` (see envs/prod/main.tf).
variable "environment_variables" {
  type    = map(string)
  default = {}
}

# Non-secret SSM *parameter names* (not values) — config.py's lazy loader
# reads these to know which parameter to fetch at cold start. The actual
# secret values are never passed through Terraform here; only names/ARNs.
variable "secret_key_ssm_name" {
  type = string
}

variable "anthropic_api_key_ssm_name" {
  type = string
}

variable "zeptomail_api_key_ssm_name" {
  type = string
}

variable "ssm_parameter_arns" {
  description = "ARNs the Lambda execution role is allowed to GetParameter on"
  type        = list(string)
}
