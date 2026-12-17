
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

variable "domain_name" {
  type        = string
  description = "Domain name"
}

variable "website_bucket" {
  type        = string
  description = "Bucket containing website files"
}

variable "cloudfront_cert_arn" {
  type        = string
  description = "Bucket containing website files"
}

variable "zone_id" {
  type = string
}

variable "cognito_user_pool_id" {
  type = string
  description = "User pool id"
}

variable "cognito_user_pool_client_id" {
  type = string
  description = "User pool client id"
}

variable "cognito_user_pool_domain" {
  type = string
  description = "User pool domain"
}

variable "web_auth_role_name" {
  type = string
  description = "Name of web auth role"
}

data "aws_s3_bucket" "website_bucket" {
  bucket = var.website_bucket
}

data "aws_iam_role" "web_auth" {
  name = var.web_auth_role_name
}

locals {
  tags = {
    ProvisionedBy = "Terraform"
    SourceRepo    = "https://github.com/nhopcroft/janus/"
    SourceLink    = "https://github.com/nhopcroft/janus/tree/main/terraform/stacks/web"
    Environment   = var.deployment_environment
    Stack         = "web"
    Service       = "infrastructure"
  }
  suffix = var.deployment_environment == "prod" ? "" : "-${var.deployment_environment}"
}
