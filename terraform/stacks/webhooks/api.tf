

resource "aws_api_gateway_rest_api" "api" {
  #ts:skip=AWS.APIGateway.NetworkSecurity.Medium.0570 This will be addressed in a future PR

  name = "api${local.suffix}"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  lifecycle {
    create_before_destroy = true
  }
  tags = local.tags
}

# define /incoming resource
resource "aws_api_gateway_resource" "api_webhook" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_rest_api.api.root_resource_id
  path_part   = "webhook"
}

resource "aws_api_gateway_resource" "api_webhook" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  parent_id   = aws_api_gateway_resource.api_webhook.id
  path_part   = "github"
}

# method to handle all /incoming requests
resource "aws_api_gateway_method" "api_webhook" {
  # checkov:skip=CKV_AWS_59:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_53:This will be addressed in a future PR
  #ts:skip=AWS.APGM.IS.LOW.0056 This will be addressed in a future PR
  rest_api_id   = aws_api_gateway_rest_api.api.id
  resource_id   = aws_api_gateway_resource.api_webhook.id
  http_method   = "ANY"
  authorization = "NONE"
}

resource "aws_api_gateway_method_response" "api_webhook_incoming_sqs" {
  rest_api_id = aws_api_gateway_rest_api.devops_api.id
  resource_id = aws_api_gateway_resource.api_webhook.id
  http_method = aws_api_gateway_method.api_webhook.http_method
  status_code = "200"
}

resource "aws_api_gateway_integration_response" "api_webhook_incoming_sqs" {
  rest_api_id = aws_api_gateway_rest_api.devops_api.id
  resource_id = aws_api_gateway_resource.api_webhook.id
  http_method = aws_api_gateway_method.api_webhook.http_method
  status_code = aws_api_gateway_method_response.api_webhook_incoming_sqs.status_code
}

# send /incoming requests to SQS
resource "aws_api_gateway_integration" "api_webhook_incoming_sqs" {
  rest_api_id = aws_api_gateway_rest_api.devops_api.id
  resource_id = aws_api_gateway_resource.api_github_webhook.id
  http_method = aws_api_gateway_method.api_github_webhook.http_method

  integration_http_method = "POST"
  type                    = "AWS"
  uri                     = "arn:aws:apigateway:${var.region}:sqs:path/${data.aws_caller_identity.current.account_id}/${aws_sqs_queue.github_webhook.name}"

  credentials = var.github_webhook_role_arn

  request_parameters = {
    "integration.request.header.Content-Type" = "'application/x-amz-json-1.0'",
    "integration.request.header.X-Amz-Target" = "'AmazonSQS.SendMessage'"
  }

  request_templates = {
    "application/json" = templatefile("${path.module}/templates/gh-webhook-request.json.tftpl", {
      QueueUrl = aws_sqs_queue.webhook.url
    })
  }
}

# redeploy based on upstream resource changes
resource "aws_api_gateway_deployment" "api_alpha" {
  rest_api_id = aws_api_gateway_rest_api.api.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_method.api_webhook.id,
      aws_api_gateway_resource.api_webhook.id,
      aws_api_gateway_integration.webhook_incoming_sqs.id,
      aws_api_gateway_integration.webhook_incoming_sqs.request_templates,
      aws_api_gateway_method_response.webhook_incoming_sqs.id
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_deployment" "api_beta" {
  rest_api_id = aws_api_gateway_rest_api.api.id

  triggers = {
    redeployment = sha1(jsonencode([
      "INDEX=0"
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_deployment" "api_stable" {
  rest_api_id = aws_api_gateway_rest_api.api.id

  triggers = {
    redeployment = sha1(jsonencode([
      "INDEX=0"
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

# maintain stages for deployments
resource "aws_api_gateway_stage" "api_alpha" {
  # checkov:skip=CKV_AWS_76:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_51:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_29:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_120:This will be addressed in a future PR
  #ts:skip=AWS.APIGateway.Logging.Medium.0567 This will be addressed in a future PR

  deployment_id        = aws_api_gateway_deployment.api_alpha.id
  rest_api_id          = aws_api_gateway_rest_api.api.id
  stage_name           = "alpha"
  xray_tracing_enabled = true
  
  tags = local.tags
}
resource "aws_api_gateway_stage" "api_beta" {
  # checkov:skip=CKV_AWS_76:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_51:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_29:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_120:This will be addressed in a future PR
  #ts:skip=AWS.APIGateway.Logging.Medium.0567 This will be addressed in a future PR

  deployment_id        = aws_api_gateway_deployment.api_beta.id
  rest_api_id          = aws_api_gateway_rest_api.api.id
  stage_name           = "beta"
  xray_tracing_enabled = true
  
  tags = local.tags

  lifecycle {
    ignore_changes = [ deployment_id ]
  }
}

resource "aws_api_gateway_stage" "api_stable" {
  # checkov:skip=CKV_AWS_76:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_51:This will be addressed in a future PR
  # checkov:skip=CKV2_AWS_29:This will be addressed in a future PR
  # checkov:skip=CKV_AWS_120:This will be addressed in a future PR
  #ts:skip=AWS.APIGateway.Logging.Medium.0567 This will be addressed in a future PR

  deployment_id        = aws_api_gateway_deployment.api_stable.id
  rest_api_id          = aws_api_gateway_rest_api.api.id
  stage_name           = "stable"
  xray_tracing_enabled = true
  
  tags = local.tags

  lifecycle {
    ignore_changes = [ deployment_id ]
  }
}

# Enable logging on all stages
resource "aws_api_gateway_method_settings" "api_all_alpha" {
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR

  rest_api_id = aws_api_gateway_rest_api.api.id
  stage_name  = aws_api_gateway_stage.api_alpha.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled = true
    logging_level   = "INFO"
  }
}

resource "aws_api_gateway_method_settings" "api_all_beta" {
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR

  rest_api_id = aws_api_gateway_rest_api.api.id
  stage_name  = aws_api_gateway_stage.api_beta.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled = true
    logging_level   = "INFO"
  }
}
resource "aws_api_gateway_method_settings" "api_all_stable" {
  # checkov:skip=CKV_AWS_225:This will be addressed in a future PR

  rest_api_id = aws_api_gateway_rest_api.api.id
  stage_name  = aws_api_gateway_stage.api_stable.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled = true
    logging_level   = "INFO"
  }
}

resource "aws_api_gateway_authorizer" "cognito" {
  name            = "cognito${local.suffix}"
  rest_api_id     = aws_api_gateway_rest_api.api.id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [var.cognito_user_pool_arn]
  identity_source = "method.request.header.Authorization"
}
