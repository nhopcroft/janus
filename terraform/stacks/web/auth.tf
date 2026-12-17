
data "archive_file" "authentication" {
  type        = "zip"
  output_path = "${path.module}/authentication.zip"

  source {
    filename = "index.js"
    content  = file("${path.module}/auth/index.js")
  }

  source {
    filename = "handler.js"
    content  = file("${path.module}/auth/handler.js")
  }

  # Lambda@Edge does not support custom environment variables.
  source {
    filename = "config.json"
    content = jsonencode({
      site_url      = "https://${var.web_site_name}"
      region        = var.region
      user_pool_id  = var.cognito_user_pool_id
      client_id     = var.cognito_user_pool_client_id
      domain        = var.cognito_user_pool_domain
    })
  }
}

resource "aws_iam_role_policy_attachment" "authentication_logs" {
  provider   = aws.edge
  role       = data.aws_iam_role.web_auth.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "authentication" {
  provider         = aws.edge
  function_name    = "web-auth-${var.deployment_environment}"
  description      = "Cognito authentication for the devops CloudFront site"
  role             = data.aws_iam_role.web_auth.arn
  runtime          = "nodejs22.x"
  handler          = "index.handler"
  architectures    = ["x86_64"]
  memory_size      = 128
  timeout          = 5
  publish          = true
  filename         = data.archive_file.authentication.output_path
  source_code_hash = data.archive_file.authentication.output_base64sha256

  depends_on = [
    aws_iam_role_policy_attachment.authentication_logs,
    aws_iam_role_policy_attachment.service_navigation
  ]
}
