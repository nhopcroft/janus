
resource "aws_s3_bucket" "prz378" {
    bucket = "prz378.com"
}

resource "aws_s3_object" "index" {
  bucket        = aws_s3_bucket.prz378.id
  key           = "index.html"
  source        = "files/index.html"
  etag          = filemd5("files/index.html")
  content_type  = "text/html; charset=utf-8"
  cache_control = "no-cache, no-store, must-revalidate"
}

resource "aws_s3_object" "stylesheet" {
  bucket        = aws_s3_bucket.prz378.id
  key           = "styles.css"
  source        = "files/styles.css"
  etag          = filemd5("files/styles.css")
  content_type  = "text/css; charset=utf-8"
  cache_control = "no-cache, no-store, must-revalidate"
}

resource "aws_s3_object" "icon" {
  bucket        = aws_s3_bucket.prz378.id
  key           = "favicon.svg"
  source        = "files/favicon.svg"
  etag          = filemd5("files/favicon.svg")
  content_type  = "image/svg+xml"
  cache_control = "no-cache, no-store, must-revalidate"
}

resource "aws_s3_object" "map" {
  bucket        = aws_s3_bucket.prz378.id
  key           = "map.html"
  source        = "files/map.html"
  etag          = filemd5("files/map.html")
  content_type  = "text/html; charset=utf-8"
  cache_control = "no-cache, no-store, must-revalidate"
}
