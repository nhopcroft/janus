
resource "aws_s3_bucket" "prz378" {
    bucket = "prz378.com"
}

resource "aws_s3_object" "index" {
  bucket        = aws_s3_bucket.prz378.id
  key           = "index${local.suffix}.html"
  source        = "files/index.html"
  etag          = filemd5("files/index.html")
  content_type  = "text/html; charset=utf-8"
  cache_control = "no-cache, no-store, must-revalidate"
}
