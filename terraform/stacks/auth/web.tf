data "aws_iam_policy_document" "assume_role_web" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = [
        "cloudfront.amazonaws.com",
        "edgelambda.amazonaws.com",
        "lambda.amazonaws.com"
      ]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "web_auth" {
  name               = "web-auth"
  path               = "/"
  assume_role_policy = data.aws_iam_policy_document.assume_role_web.json

  managed_policy_arns = [
    data.aws_iam_policy.AmazonAPIGatewayPushToCloudWatchLogs.arn
  ]
}

data "aws_iam_policy_document" "web_auth_logs_attach" {
  statement {
    effect = "Allow"
    sid    = "AllowFlowLogsRolePass"
    actions = [
      "iam:AttachRolePolicy",
      "iam:GetRole",
      "iam:ListAttachedRolePolicies",
      "iam:PassRole",
    ]

    resources = [aws_iam_role.web_auth.arn]
  }
}

resource "aws_iam_role_policy" "web_auth_logs_attach" {
  name   = "web-auth-logs-attach"
  role   = var.stack_role_id
  policy = data.aws_iam_policy_document.web_auth_logs_attach.json
}
