resource "aws_iam_policy" "dynamobd_policy" {
  name = "project-3-dynamobd-role"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "dynamodb:GetItem",
        "dynamodb:PutItem",
        "dynamodb:Query"
      ]
      Resource = aws_dynamodb_table.incident_table.arn
    }]
  })

  tags = {
    Name    = "dynamodb-Role"
    Project = "project-3"
  }
}

resource "aws_iam_role_policy_attachment" "dynamodb_attach" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.dynamobd_policy.arn
}