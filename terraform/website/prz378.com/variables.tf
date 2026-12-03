
variable "region" {
  type        = string
  description = "The AWS region for the Cognito user pool."
}

variable "deployment_environment" {
  type        = string
  description = "The deployment environment for this Cognito user pool."
}

variable "short_name" {
    type        = string
    description = "Domain short name"
}

locals {
  tags = {
    ProvisionedBy = "Terraform"
    SourceRepo    = "https://github.com/nhopcroft/janus/"
    SourceLink    = "https://github.com/nhopcroft/janus/tree/main/terraform/website/prz378.com"
    Environment   = var.deployment_environment
    Stack         = "website/prz378.com"
    Service       = "infrastructure"
  }
  suffix = length(var.deployment_environment) > 0 ? "-${var.deployment_environment}" : ""
}
