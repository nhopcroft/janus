
resource "aws_acm_certificate" "prz378" {
    domain_name = local.domain_name
    validation_method = "DNS"
}
