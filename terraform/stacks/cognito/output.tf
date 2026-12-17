
output "TF_VAR_cognito_user_pool_id" {
  value = aws_cognito_user_pool.pool.id
  description = "User pool id"
}

output "TF_VAR_cognito_user_pool_client_id" {
  value = aws_cognito_user_pool_client.web.id
  description = "User pool client id"
}

output "TF_VAR_cognito_user_pool_domain_id" {
  value = aws_cognito_user_pool_domain.user_pool.id
  description = "User pool domain"
}
