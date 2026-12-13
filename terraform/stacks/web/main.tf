
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${var.short_name}-web-${var.deployment_environment}"
  description                       = "Private S3 access for the ${var.short_name} web page"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  comment             = "${var.short_name} Web Interface (${var.deployment_environment})"
  default_root_object = "index${local.suffix}.html"
  price_class         = "PriceClass_100"

  origin {
    domain_name              = data.aws_s3_bucket.website_bucket.bucket_regional_domain_name
    origin_id                = "${var.short_name}-web-s3"
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id       = "${var.short_name}-web-s3"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    min_ttl                = 0
    default_ttl            = 0
    max_ttl                = 0

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    #lambda_function_association {
    #  event_type   = "viewer-request"
    #  lambda_arn   = aws_lambda_function.authentication.qualified_arn
    #  include_body = false
    #}
  }

  origin {
    domain_name = var.domain_name
    origin_id   = "${var.short_name}-api"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  ordered_cache_behavior {
    path_pattern           = "/api/*"
    target_origin_id       = "${var.short_name}-api"
    viewer_protocol_policy = "https-only"
    allowed_methods        = ["GET", "HEAD", "OPTIONS", "PUT", "PATCH", "POST", "DELETE"]
    cached_methods         = ["GET", "HEAD"]
    min_ttl                = 0
    default_ttl            = 0
    max_ttl                = 0
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization", "Content-Type", "Origin"]

      cookies {
        forward = "none"
      }
    }

    #lambda_function_association {
    #  event_type   = "viewer-request"
    #  lambda_arn   = aws_lambda_function.authentication.qualified_arn
    #  include_body = false
    #}
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn = var.cloudfront_cert_arn
    ssl_support_method  = "sni-only"
  }
  aliases = [
    "${var.domain_name}"
  ]

  tags = local.tags
}

resource "aws_route53_record" "cloudfront" {
  for_each = aws_cloudfront_distribution.site.aliases
  zone_id  = var.zone_id
  name     = each.value
  type     = "A"

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }
}

data "aws_iam_policy_document" "origin_bucket_policy" {
  statement {
    sid    = "AllowCloudFrontServicePrincipalReadWrite"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions = [
      "s3:GetObject",
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.website_bucket.arn}/*",
    ]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.site.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "b" {
  bucket = aws_s3_bucket.website_bucket.bucket
  policy = data.aws_iam_policy_document.origin_bucket_policy.json
}
