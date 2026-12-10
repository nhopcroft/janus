
variable "deployment_environment" {
  type        = string
  description = "The deployment environment (e.g. dev, staging, prod)."
  sensitive   = false
  default = ""
}

variable "domain" {
  type = string
  description = "Name of the domain to configure"
  sensitive = false
  default = "prz378.com"
}

variable "cloudfront_cert_arn" {
  type = string
  description = "ARN of certificate for domain"
  default = ""
}

data "aws_acm_certificate" "certificate" {
  count = var.cloudfront_cert_arn != "" ? 1 : 0
  domain = var.domain
  most_recent = true
}

locals {
  tags = {
    ProvisionedBy = "Terraform"
    SourceRepo = "https://github.com/nhopcroft/janus/"
    SourceLink = "https://github.com/nhopcroft/janus/tree/main/terraform/stacks/dns"
    Environment = var.deployment_environment != "" ? var.deployment_environment : "n/a"
    Stack = "DNS"
    Note = "This stack contains DNS resources"
  }
  suffix = length(var.deployment_environment) > 0 ? "-${var.deployment_environment}" : ""
}
