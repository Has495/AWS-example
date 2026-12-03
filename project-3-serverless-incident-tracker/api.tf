resource "aws_api_gateway_rest_api" "project3" {
  name        = "project3-api"
  description = "API Gateway for Project 3"
}

resource "aws_api_gateway_resource" "project3_resource" {
  rest_api_id = aws_api_gateway_rest_api.project3.id
  parent_id   = aws_api_gateway_rest_api.project3.root_resource_id
  path_part   = "project3"
}

resource "aws_api_gateway_method" "project3GET" {
  rest_api_id   = aws_api_gateway_rest_api.project3.id
  resource_id   = aws_api_gateway_resource.project3_resource.id
  http_method   = "GET"
  authorization = "AWS_IAM"
}

resource "aws_api_gateway_method" "project3POST" {
  rest_api_id   = aws_api_gateway_rest_api.project3.id
  resource_id   = aws_api_gateway_resource.project3_resource.id
  http_method   = "POST"
  authorization = "AWS_IAM"
}

# Lambda integration for GET
resource "aws_api_gateway_integration" "lambda_get" {
  rest_api_id             = aws_api_gateway_rest_api.project3.id
  resource_id             = aws_api_gateway_resource.project3_resource.id
  http_method             = aws_api_gateway_method.project3GET.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.project3.invoke_arn
}

# Lambda integration for POST
resource "aws_api_gateway_integration" "lambda_post" {
  rest_api_id             = aws_api_gateway_rest_api.project3.id
  resource_id             = aws_api_gateway_resource.project3_resource.id
  http_method             = aws_api_gateway_method.project3POST.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.project3.invoke_arn
}




resource "aws_api_gateway_deployment" "project3" {
  rest_api_id = aws_api_gateway_rest_api.project3.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_integration.lambda_get.id,
      aws_api_gateway_integration.lambda_post.id,
      aws_api_gateway_method.project3GET.id,
      aws_api_gateway_method.project3POST.id
    ]))
  }

  depends_on = [
    aws_api_gateway_integration.lambda_get,
    aws_api_gateway_integration.lambda_post
  ]

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "project3" {
  rest_api_id   = aws_api_gateway_rest_api.project3.id
  deployment_id = aws_api_gateway_deployment.project3.id
  stage_name    = "dev"
}
