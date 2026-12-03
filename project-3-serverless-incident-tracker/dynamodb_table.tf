resource "aws_dynamodb_table" "incident_table" {
  name         = "my-incident-table"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  tags = {
    Name        = "MyIncidentTable"
    Environment = "Lab"
  }
}

output "dynamodb_table_arn" {
  value = aws_dynamodb_table.incident_table.arn
}