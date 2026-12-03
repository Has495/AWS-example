resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "project_3_lambda_errors"
  alarm_description   = "Alarm when Lambda has errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = 300
  statistic           = "Sum"
  threshold           = 0
  dimensions = {
    FunctionName = aws_lambda_function.project3.function_name
  }
}