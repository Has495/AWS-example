# Project 3 — AWS Serverless IT Incident Tracker

**Terraform · Amazon API Gateway · AWS Lambda (Python 3.13) · DynamoDB · IAM · CloudWatch**

## 1. Project Overview

I built and tested a serverless IT incident tracking API on AWS to develop my skills in cloud infrastructure, Python, security, monitoring and troubleshooting. The application allows an authorised client to create an incident using HTTP `POST` and retrieve it using HTTP `GET`.

I provisioned the infrastructure using **Terraform** in **eu-west-2 (London)**. The API uses **AWS IAM authorisation**; Lambda runs the Python application; DynamoDB stores incidents; and CloudWatch records Lambda errors and evaluates an alarm.

A major goal was to investigate issues myself rather than simply make the first deployment work. During this project, I fixed a broken Lambda deployment package, a Python control-flow bug, duplicate-write logic, API authentication confusion and error-handling problems.

### Key features

- Create incidents with `POST /dev/project3`.
- Retrieve an incident with `GET /dev/project3?id=INC-001`.
- Secure API methods using IAM and Signature Version 4 (SigV4) signed requests.
- Reject missing incident fields and malformed JSON with `400 Bad Request`.
- Prevent duplicate incident IDs with a DynamoDB conditional write and return `409 Conflict`.
- Monitor Lambda execution errors with CloudWatch Logs, metrics and an alarm.
- Provision, update and remove resources with Terraform.

## 2. AWS Architecture

![AWS Serverless IT Incident Tracker architecture](images/project3-architecture.png)

**Request flow:**

1. A developer or client sends an IAM-signed GET or POST request to the API Gateway REST API.
2. API Gateway checks the request signature and the caller's permissions, then invokes Lambda using proxy integration.
3. The Python Lambda handler validates the request and uses DynamoDB `PutItem` or `GetItem` against the `my-incident-table` table (`id` is the partition key).
4. Lambda returns an appropriate HTTP response through API Gateway.
5. CloudWatch collects Lambda logs and the `AWS/Lambda` **Errors** metric; an alarm evaluates whether errors were recorded in a five-minute period.
6. Terraform manages the AWS infrastructure and its dependencies.

> The diagram represents the deployed architecture. API Gateway console method tests verify service integration; an externally signed request is also needed to verify IAM-protected access.

## 3. Technologies Used

| Technology | How I used it |
|---|---|
| Terraform | Defined API Gateway, Lambda, DynamoDB, IAM and CloudWatch resources as code |
| Amazon API Gateway | Exposed REST GET and POST methods on `/project3` in the `dev` stage |
| AWS Lambda | Executed the incident-handling application using Python 3.13 |
| Amazon DynamoDB | Stored incidents using a string `id` partition key and on-demand billing |
| AWS IAM | Controlled API invocation and Lambda access to DynamoDB |
| AWS Signature Version 4 | Signed requests to the IAM-protected API endpoint |
| Amazon CloudWatch | Inspected Lambda logs, error metrics and alarm state history |
| AWS CLI / cURL | Inspected deployments, investigated failures and tested the API |
| Git / GitHub | Version control and project documentation |

## 4. Infrastructure as Code and Deployment

The Terraform configuration provisions:

- An API Gateway REST API, `/project3` resource, GET/POST methods, Lambda proxy integrations, deployment and `dev` stage.
- A Lambda function named `project3-function`, deployed from `lambda_project3.zip` with the handler `lambda_function.lambda_handler`.
- A DynamoDB table named `my-incident-table` with `PAY_PER_REQUEST` billing and an `id` string partition key.
- A Lambda execution role, a DynamoDB access policy, a basic Lambda logging policy attachment and permission for API Gateway to invoke Lambda.
- A CloudWatch metric alarm named `project_3_lambda_errors`.

### Deploying the project

The prerequisites are Terraform, AWS CLI credentials for an account with appropriate permissions, Python 3.13-compatible Lambda source and a ZIP utility. **AWS resources can incur charges**; review the plan before applying.

From the Terraform project directory:

```bash
# Package the handler at the root of the ZIP archive
zip -j lambda_project3.zip lambda_function.py
unzip -l lambda_project3.zip

# Prepare and review the infrastructure
terraform init
terraform fmt
terraform validate
terraform plan

# Apply only after reviewing resources, permissions and potential charges
terraform apply
```

The Lambda handler configuration is:

```hcl
handler = "lambda_function.lambda_handler"
runtime = "python3.13"
```

After editing Python code, I rebuilt the ZIP, checked `terraform plan` for the changed `source_code_hash` and deployed the update through Terraform. I used the same process to introduce monitoring resources.

### API and IAM security

Both API Gateway methods use `authorization = "AWS_IAM"`. An external caller needs valid AWS credentials, a SigV4-signed request and appropriate `execute-api:Invoke` permission.

The Lambda execution role is separate from the caller's identity: it authorises Lambda to read and write the DynamoDB table. No application access keys are embedded in the Python code.

> The live API URL and account identifiers are intentionally omitted here. After deployment, copy the invoke URL from the API Gateway `dev` stage and append `/project3`.

## 5. API Testing and Results

I tested the handler directly in Lambda, the REST integrations using the API Gateway console and external GET access using a SigV4-signed cURL request.

### Example incident

```json
{
  "id": "INC-001",
  "title": "Network Outage",
  "description": "University Wi-Fi is unavailable",
  "severity": "High"
}
```

### Observed tests

| Scenario | Observed result | Outcome |
|---|---|---|
| Lambda POST — create a valid incident | `201 Created` | Passed |
| Lambda GET — retrieve `INC-001` from DynamoDB | `200 OK`, incident details returned | Passed |
| API Gateway console POST | `201 Created` | Passed |
| API Gateway console GET | `200 OK`, incident returned | Passed |
| External unsigned GET request | `403 Forbidden` | Rejected, as expected for protected API; investigated path/deployment too |
| External SigV4-signed GET request | `200 OK`, incident details returned | Passed |
| POST — missing required fields | `400 Bad Request` | Passed |
| POST — create a new ID, then repeat the same ID | `201 Created`, then `409 Conflict` | Passed |
| POST — malformed JSON, after exception-handling fix | `400 Bad Request` | Passed |

### Additional regression cases

The handler is designed to return `404 Not Found` for an unknown incident, `400 Bad Request` when GET has no ID and `405 Method Not Allowed` for unsupported HTTP methods. These are **expected behaviours**, but their final regression-test results were not recorded in the project notes used to prepare this README; verify them before marking them as passed.

### Duplicate prevention

The application prevents overwriting an existing incident with an atomic DynamoDB condition:

```python
ConditionExpression="attribute_not_exists(id)"
```

When DynamoDB raises `ConditionalCheckFailedException`, the handler returns a `409 Conflict` response. This is safer than performing a separate read and then writing, which could introduce a race condition.

## 6. CloudWatch Monitoring

I created a CloudWatch metric alarm that monitors Lambda execution errors:

```hcl
metric_name         = "Errors"
namespace           = "AWS/Lambda"
statistic           = "Sum"
period              = 300
evaluation_periods  = 1
comparison_operator = "GreaterThanThreshold"
threshold           = 0

dimensions = {
  FunctionName = aws_lambda_function.project3.function_name
}
```

The alarm detects one or more unhandled Lambda execution errors during an evaluated five-minute period. Returning an application-level `400` or `409` response **does not itself count as a Lambda execution error**.

### Verified failure and alarm history — 2 December 2026

I deliberately tested malformed JSON before the handler caught `JSONDecodeError`. The invocation failed, and CloudWatch recorded real errors:

| UTC metric period | Error count (`Sum`) |
|---|---:|
| 10:15 | 0 |
| 10:20 | 3 |
| 10:25 | 1 |
| 10:30 | 0 |

CloudWatch alarm history showed:

- **10:24 UTC:** `OK` → `ALARM`.
- **10:35 UTC:** `ALARM` → `OK`.

This confirmed that the alarm detected the failures and later returned to `OK` when the evaluated metric was below the threshold. I inspected both metric data and alarm history rather than relying only on the alarm's current state.

Useful investigation commands:

```bash
aws cloudwatch describe-alarms \
  --alarm-names project_3_lambda_errors \
  --region eu-west-2

aws cloudwatch describe-alarm-history \
  --alarm-name project_3_lambda_errors \
  --history-item-type StateUpdate \
  --region eu-west-2

aws logs tail /aws/lambda/project3-function --region eu-west-2
```

## 7. Troubleshooting: Problems, Investigations and Fixes

These were real issues encountered while building and testing this project — including small mistakes that were valuable learning experiences.

### 7.1 Lambda `Runtime.HandlerNotFound`: my 34-byte ZIP file

**Symptom:** The function could not start:

```text
Handler 'lambda_handler' missing on module 'lambda_function'
Runtime.HandlerNotFound
```

**Investigation:** I compared the Terraform handler setting with the ZIP contents using `unzip -l lambda_project3.zip`. The archive contained `lambda_function.py` at the correct path, but it was only **34 bytes** — clearly not my full incident tracker.

**Fix:** I verified the Python source, rebuilt the ZIP and updated Lambda using Terraform. A later test executed successfully.

**Lesson:** Terraform can deploy successfully even when the application package contains the wrong or outdated code. Check both archive structure **and contents**.

### 7.2 GET returned a placeholder message instead of an incident

**Symptom:** A GET test returned `200` with `"IT Incident API is working"`, rather than the incident record.

**Investigation:** A placeholder `return` statement was positioned before the GET branch, so Python exited the function before reaching `table.get_item()`.

**Fix:** I removed the early return and restored the GET control flow. A subsequent Lambda GET test returned `INC-001` from DynamoDB.

**Lesson:** An HTTP `200` does not necessarily mean the response is correct; verify its content too.

### 7.3 Python indentation and validation order

**Symptom:** While improving the handler, I misplaced blocks and `return` statements; some code was unintentionally outside the POST handler.

**Investigation:** I reviewed function indentation and control flow, and used `python3 -m py_compile lambda_function.py` as a syntax check during development.

**Fix:** I moved validation and database operations into the POST branch, with the correct `try`/`except` and `return` indentation.

**Lesson:** Python indentation defines code structure. Syntax checks catch some mistakes before they reach AWS.

### 7.4 Duplicate DynamoDB writes

**Symptom:** My first attempt at duplicate protection called `put_item()` twice — once before and once inside a `try` block. A newly created record would then fail the second conditional write.

**Fix:** I kept **one** conditional `put_item()` within `try` and caught only `ConditionalCheckFailedException` to return `409` for an existing ID.

**Verification:** The first POST returned `201`; repeating the ID returned `409`.

**Lesson:** An atomic conditional write is the correct way to enforce uniqueness; avoid extra writes and read-then-write races.

### 7.5 API Gateway endpoint, path and DNS confusion

**Symptom:** An early cURL test from VS Code failed with `Could not resolve host` for an API ID used in an earlier deployment. Another test against `/dev` returned `403`.

**Investigation:** I checked the current API's ID in AWS, copied the `dev` stage invoke URL and confirmed the actual resource path was `/project3`. I also tested from another terminal.

**Fix:** I switched to the current endpoint and used `/dev/project3`. A later call successfully reached API Gateway. The precise cause of the earlier DNS resolution failure was not conclusively established; the API ID and request path also needed correction.

**Lesson:** Verify hostname resolution, API ID, stage, resource path and HTTP method before treating every failure as an IAM issue.

### 7.6 `403 MissingAuthenticationTokenException` on the external API

**Symptom:** A plain cURL GET to `/dev/project3?id=INC-001` was rejected with `403 Forbidden`.

**Investigation:** I checked the current API methods with `aws apigateway get-resources`, confirmed the `dev` stage's deployment ID and exported the deployed OpenAPI definition. The export contained both `get` and `post` under `/project3`.

**Fix / verification:** I sent a SigV4-signed GET request using an AWS identity authorised to invoke the API. It returned **`200 OK`** with the incident record.

**Lesson:** With `AWS_IAM` authorisation, requests need a valid signature **and** the right permissions. `MissingAuthenticationTokenException` can also indicate incorrect paths or methods, so verify deployment and routing first.

### 7.7 Local Python dependencies and SSL certificate verification

**Symptom:** My local test script first failed with `ModuleNotFoundError: No module named 'boto3'`. A global `pip install` was blocked by an `externally-managed-environment` error. Installation inside a virtual environment then hit `SSLCertVerificationError`.

**Workaround:** I used Lambda console tests, API Gateway console tests, AWS CLI and cURL to continue testing without bypassing certificate checks. The local certificate trust problem remained a separate environment issue.

**Lesson:** Separate local tooling failures from AWS service failures, and do not disable TLS verification as an expedient fix.

### 7.8 Malformed JSON crashed the handler

**Symptom:** An intentionally malformed request body raised `JSONDecodeError` at `json.loads(event["body"])` and caused a Lambda execution failure.

**Fix:** I added a `try`/`except json.JSONDecodeError` around parsing and returned a controlled `400 Bad Request` with `"Invalid JSON format"`.

**Verification:** The repeated test returned HTTP `400` rather than a runtime error.

**Lesson:** Invalid client input should be handled as an application response instead of becoming an unhandled Lambda failure.

### 7.9 CloudWatch showed `OK` after a real error

**Symptom:** I checked the alarm after generating Lambda errors, but its **current** state was `OK`.

**Investigation:** I queried the error metrics for five-minute periods and reviewed `describe-alarm-history`. The metric showed four errors across the 10:20 and 10:25 periods; the alarm history showed `OK → ALARM → OK`.

**Resolution:** The alarm had actually triggered and then recovered when errors were no longer recorded in its evaluation window.

**Lesson:** Current alarm state is only a snapshot. Use historical metrics and state transitions to reconstruct what happened.

### 7.10 Terraform resource-name and dependency mistakes

**Symptom:** My initial API integration and deployment configuration referred to Terraform resource names that did not match the declared Lambda and integration resources.

**Fix:** I corrected the references, checked dependencies, validated the configuration and generated a successful plan before deploying.

**Lesson:** Terraform references must use the exact declared resource identifiers; a logical dependency graph matters for reliable API deployments.

## 8. Lessons Learned and Future Improvements

This project improved my confidence with **serverless AWS architecture, Infrastructure as Code, IAM security, Python, DynamoDB data integrity and monitoring**. The strongest learning came from fixing real failures, testing each layer independently and proving the result with AWS output.

For a production-style next iteration, I would:

- Add automated unit and integration tests, including all error-path regression cases.
- Validate input types, lengths and allowed severity values; avoid logging full request payloads that might contain sensitive incident details.
- Add structured application logging and explicit log retention.
- Use a CI/CD workflow to build and verify the Lambda ZIP automatically before deployment.
- Consider SNS notifications, tighter IAM permissions and API throttling.
- Add a frontend and support updating/resolving incidents.

### Cleanup

After collecting test evidence and completing the lab, review and destroy resources to avoid unnecessary charges:

```bash
terraform plan -destroy
terraform destroy
```
