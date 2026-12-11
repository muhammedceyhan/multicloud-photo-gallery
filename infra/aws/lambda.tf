# One code package (app/backend), two functions:
#   api       - behind API Gateway (HTTP)
#   thumbnail - triggered by S3 ObjectCreated on uploads/ (event, not HTTP)

# node_modules must be installed first (npm ci --omit=dev in app/backend; the
# pipeline does this on a linux/x64 runner so sharp gets the right binary).
data "archive_file" "backend" {
  type        = "zip"
  source_dir  = "${path.module}/../../app/backend"
  output_path = "${path.module}/.build/backend.zip"
  excludes    = ["test", "package-lock.json"]
}

data "aws_iam_policy_document" "lambda_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

locals {
  lambda_env = {
    GCP_KEY_SECRET_ID = aws_secretsmanager_secret.gcp_key.arn
    S3_BUCKET         = aws_s3_bucket.uploads.bucket
  }
}

# ---------- API function ----------
resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/lambda/${var.project}-api"
  retention_in_days = 7
}

resource "aws_iam_role" "api" {
  name               = "${var.project}-api-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_trust.json
}

data "aws_iam_policy_document" "api" {
  statement {
    actions = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
    resources = [
      "${aws_s3_bucket.uploads.arn}/uploads/*",
      "${aws_s3_bucket.uploads.arn}/thumbnails/*",
    ]
  }
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.gcp_key.arn]
  }
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.api.arn}:*"]
  }
}

resource "aws_iam_role_policy" "api" {
  name   = "api"
  role   = aws_iam_role.api.id
  policy = data.aws_iam_policy_document.api.json
}

resource "aws_lambda_function" "api" {
  function_name    = "${var.project}-api"
  role             = aws_iam_role.api.arn
  runtime          = "nodejs22.x"
  handler          = "src/api.handler"
  filename         = data.archive_file.backend.output_path
  source_code_hash = data.archive_file.backend.output_base64sha256
  memory_size      = 512
  timeout          = 15

  environment {
    variables = local.lambda_env
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.api.name
  }

  depends_on = [aws_iam_role_policy.api]
}

# ---------- Thumbnail function (S3 event) ----------
resource "aws_cloudwatch_log_group" "thumbnail" {
  name              = "/aws/lambda/${var.project}-thumbnail"
  retention_in_days = 7
}

resource "aws_iam_role" "thumbnail" {
  name               = "${var.project}-thumbnail-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_trust.json
}

data "aws_iam_policy_document" "thumbnail" {
  statement {
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.uploads.arn}/uploads/*"]
  }
  statement {
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.uploads.arn}/thumbnails/*"]
  }
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.gcp_key.arn]
  }
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.thumbnail.arn}:*"]
  }
}

resource "aws_iam_role_policy" "thumbnail" {
  name   = "thumbnail"
  role   = aws_iam_role.thumbnail.id
  policy = data.aws_iam_policy_document.thumbnail.json
}

resource "aws_lambda_function" "thumbnail" {
  function_name    = "${var.project}-thumbnail"
  role             = aws_iam_role.thumbnail.arn
  runtime          = "nodejs22.x"
  handler          = "src/thumbnail.handler"
  filename         = data.archive_file.backend.output_path
  source_code_hash = data.archive_file.backend.output_base64sha256
  memory_size      = 1024
  timeout          = 30

  environment {
    variables = local.lambda_env
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.thumbnail.name
  }

  depends_on = [aws_iam_role_policy.thumbnail]
}

resource "aws_lambda_permission" "s3" {
  statement_id   = "AllowS3Invoke"
  action         = "lambda:InvokeFunction"
  function_name  = aws_lambda_function.thumbnail.function_name
  principal      = "s3.amazonaws.com"
  source_arn     = aws_s3_bucket.uploads.arn
  source_account = data.aws_caller_identity.current.account_id
}

resource "aws_s3_bucket_notification" "uploads" {
  bucket = aws_s3_bucket.uploads.id
  lambda_function {
    lambda_function_arn = aws_lambda_function.thumbnail.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "uploads/"
  }
  depends_on = [aws_lambda_permission.s3]
}
