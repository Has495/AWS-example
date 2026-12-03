resource "aws_lambda_function" "project3" {
  function_name    = "project3-function"
  role             = aws_iam_role.lambda_role.arn
  runtime          = "python3.13"
  filename         = "lambda_project3.zip"
  handler          = "lambda_function.lambda_handler"
  source_code_hash = filebase64sha256("lambda_project3.zip")

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.incident_table.name
    }
  }
}
