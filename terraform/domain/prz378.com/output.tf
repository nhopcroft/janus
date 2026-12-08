
output "TF_VAR_domain" {
    value = local.domain_name
}

output "TF_VAR_short_name" {
    value = "prz378"
}

output "TF_VAR_cloudfront_cert_arn" {
    value = aws_acm_certificate.prz378.arn
}
