output "function_name" {
  value = aws_lambda_function.app.function_name
}

output "function_arn" {
  value = aws_lambda_function.app.arn
}

output "function_url" {
  value = aws_lambda_function_url.app.function_url
}

# Just the hostname part (no scheme, no trailing slash) — what CloudFront's
# custom_origin_config needs as domain_name.
output "function_url_domain" {
  value = replace(replace(aws_lambda_function_url.app.function_url, "https://", ""), "/", "")
}
