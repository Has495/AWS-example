import boto3
import os
import json

dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(os.environ["TABLE_NAME"])


def lambda_handler(event, context):
    print(event)

    http_method = event["httpMethod"]
    if http_method == "POST":

        try:
            incident_data = json.loads(event["body"])

        except json.JSONDecodeError:
            return {
                "statusCode": 400,
                "body": json.dumps({
                    "message": "Invalid JSON format"
                })
            }


        incident_id = incident_data.get("id")
        title = incident_data.get("title")
        description = incident_data.get("description")
        severity = incident_data.get("severity")


        if not incident_id or not title or not description or not severity:
            return {
                "statusCode": 400,
                "body": json.dumps({
                    "message": "Missing required fields"
                })
            }

        try:
            table.put_item(
                Item={
                    "id": incident_id,
                    "title": title,
                    "description": description,
                    "severity": severity
                },
                ConditionExpression="attribute_not_exists(id)"
            )

            return {
                "statusCode": 201,
                "body": json.dumps({
                    "message": "Incident created successfully",
                    "id": incident_id
                })
            }

        except dynamodb.meta.client.exceptions.ConditionalCheckFailedException:
            return {
                "statusCode": 409,
                "body": json.dumps({
                    "message": "Incident with this ID already exists"
                })
            }


    elif http_method == "GET":
        query_params = event.get("queryStringParameters") or {}
        incident_id = query_params.get("id")

        if incident_id:
            response = table.get_item(
                Key={"id": incident_id}
            )

            item = response.get("Item")

            if item:
                return {
                    "statusCode": 200,
                    "body": json.dumps(item)
                }
            else:
                return {
                    "statusCode": 404,
                    "body": json.dumps({
                        "message": "Incident not found"
                    })
                }

        return {
            "statusCode": 400,
            "body": json.dumps({
                "message": "Incident ID is required"
            })
        }

    return {
        "statusCode": 405,
        "body": json.dumps({
            "message": "Method not allowed"
        })
    }