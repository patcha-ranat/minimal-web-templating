# When a website task starts, point CloudFront at the container's new address.
# Only created when use_cloudfront = true (without CloudFront there is nothing to update).
# Runs a few times a month => free tier.

data "aws_caller_identity" "current" {}

data "archive_file" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  type        = "zip"
  source_file = "${path.module}/lambda/update_origin.py"
  output_path = "${path.module}/.build/${local.project}-update_origin.zip" # one zip per workspace
}

resource "aws_iam_role" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  name = "${local.project}-update-origin"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  name = "update-origin"
  role = aws_iam_role.update_origin[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Only list tasks of this app's cluster
        Effect    = "Allow"
        Action    = "ecs:ListTasks"
        Resource  = "*"
        Condition = { ArnEquals = { "ecs:cluster" = aws_ecs_cluster.main.arn } }
      },
      {
        Effect   = "Allow"
        Action   = "ecs:DescribeTasks"
        Resource = "arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:task/${aws_ecs_cluster.main.name}/*"
      },
      {
        # Read-only, and AWS doesn't allow narrowing this action to specific resources
        Effect   = "Allow"
        Action   = "ec2:DescribeNetworkInterfaces"
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["cloudfront:GetDistributionConfig", "cloudfront:UpdateDistribution"]
        Resource = aws_cloudfront_distribution.site[0].arn
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.update_origin[0].arn}:*"
      },
    ]
  })
}

resource "aws_cloudwatch_log_group" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  name              = "/aws/lambda/${local.project}-update-origin"
  retention_in_days = var.log_retention_days
}

resource "aws_lambda_function" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  function_name    = "${local.project}-update-origin"
  role             = aws_iam_role.update_origin[0].arn
  runtime          = "python3.12"
  handler          = "update_origin.handler"
  filename         = data.archive_file.update_origin[0].output_path
  source_code_hash = data.archive_file.update_origin[0].output_base64sha256
  timeout          = 60
  memory_size      = 128

  environment {
    variables = {
      CLUSTER         = aws_ecs_cluster.main.name
      DISTRIBUTION_ID = aws_cloudfront_distribution.site[0].id
      ORIGIN_ID       = local.origin_id
    }
  }

  depends_on = [aws_cloudwatch_log_group.update_origin]
}

# Fires when one of our website tasks reaches RUNNING
resource "aws_cloudwatch_event_rule" "task_running" {
  count = var.use_cloudfront ? 1 : 0

  name        = "${local.project}-task-running"
  description = "Website task started - update the CloudFront origin"

  event_pattern = jsonencode({
    source        = ["aws.ecs"]
    "detail-type" = ["ECS Task State Change"]
    detail = {
      clusterArn    = [aws_ecs_cluster.main.arn]
      lastStatus    = ["RUNNING"]
      desiredStatus = ["RUNNING"]
    }
  })
}

resource "aws_cloudwatch_event_target" "update_origin" {
  count = var.use_cloudfront ? 1 : 0

  rule = aws_cloudwatch_event_rule.task_running[0].name
  arn  = aws_lambda_function.update_origin[0].arn
}

resource "aws_lambda_permission" "events" {
  count = var.use_cloudfront ? 1 : 0

  statement_id  = "AllowEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.update_origin[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.task_running[0].arn
}

# Run the updater once right after it's created. This matters when you switch
# use_cloudfront from false to true while a container is already running:
# no new "RUNNING" event comes, so CloudFront would otherwise keep its placeholder.
resource "aws_lambda_invocation" "initial" {
  count         = var.use_cloudfront ? 1 : 0
  function_name = aws_lambda_function.update_origin[0].function_name
  input         = jsonencode({ source = "terraform" })

  depends_on = [aws_iam_role_policy.update_origin, aws_ecs_service.app]
}
