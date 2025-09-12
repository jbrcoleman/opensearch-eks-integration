# IAM role for Lambda log transformer
resource "aws_iam_role" "log_transformer" {
  name_prefix = "${substr(local.cluster_name, 0, 20)}-log-transformer-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

# IAM policy for Lambda basic execution
resource "aws_iam_role_policy_attachment" "log_transformer_basic" {
  role       = aws_iam_role.log_transformer.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Lambda function to transform CloudWatch logs
resource "aws_lambda_function" "log_transformer" {
  filename         = "${path.module}/log_transformer.zip"
  function_name    = "${local.cluster_name}-log-transformer"
  role            = aws_iam_role.log_transformer.arn
  handler         = "index.handler"
  runtime         = "python3.9"
  timeout         = 60

  depends_on = [data.archive_file.log_transformer_zip]

  tags = {
    Environment = "dev"
    Project     = "opensearch-eks-integration"
  }
}

# Create the Lambda function code
resource "local_file" "log_transformer_code" {
  content = <<EOF
import json
import base64
import gzip
import boto3
from datetime import datetime

def handler(event, context):
    """
    Transform CloudWatch logs for OpenSearch
    """
    
    output = []
    
    for record in event['records']:
        # Decode and decompress the CloudWatch log data
        compressed_payload = base64.b64decode(record['data'])
        uncompressed_payload = gzip.decompress(compressed_payload)
        log_data = json.loads(uncompressed_payload)
        
        # Process each log event
        for log_event in log_data.get('logEvents', []):
            # Parse the log message (it's JSON from Fluent Bit)
            try:
                log_message = json.loads(log_event['message'])
                
                # Extract fields from the Fluent Bit log structure
                timestamp = log_event['timestamp']
                
                # Create OpenSearch document
                opensearch_doc = {
                    '@timestamp': datetime.fromtimestamp(timestamp / 1000).isoformat(),
                    'timestamp': timestamp,
                    'log_group': log_data.get('logGroup'),
                    'log_stream': log_data.get('logStream'),
                    'message': log_message.get('log', ''),
                    'log_type': log_message.get('log_type', 'application'),
                    'cluster_name': log_message.get('cluster_name', ''),
                    'container_name': log_message.get('kubernetes', {}).get('container_name', ''),
                    'namespace_name': log_message.get('kubernetes', {}).get('namespace_name', ''),
                    'pod_name': log_message.get('kubernetes', {}).get('pod_name', ''),
                    'host': log_message.get('kubernetes', {}).get('host', ''),
                    'labels': log_message.get('kubernetes', {}).get('labels', {}),
                    'raw_log': log_message
                }
                
            except (json.JSONDecodeError, KeyError) as e:
                # If parsing fails, create a simple document
                opensearch_doc = {
                    '@timestamp': datetime.fromtimestamp(log_event['timestamp'] / 1000).isoformat(),
                    'timestamp': log_event['timestamp'],
                    'log_group': log_data.get('logGroup'),
                    'log_stream': log_data.get('logStream'),
                    'message': log_event['message'],
                    'log_type': 'unknown',
                    'parse_error': str(e)
                }
            
            # Encode the document for Firehose
            output_record = {
                'recordId': record['recordId'],
                'result': 'Ok',
                'data': base64.b64encode(
                    (json.dumps(opensearch_doc) + '\\n').encode('utf-8')
                ).decode('utf-8')
            }
            
            output.append(output_record)
    
    return {'records': output}
EOF

  filename = "${path.module}/log_transformer.py"
}

# Create ZIP file for Lambda deployment
data "archive_file" "log_transformer_zip" {
  type        = "zip"
  source_file = local_file.log_transformer_code.filename
  output_path = "${path.module}/log_transformer.zip"
  depends_on  = [local_file.log_transformer_code]
}

# Allow Firehose to invoke the Lambda function
resource "aws_lambda_permission" "allow_firehose_rust" {
  statement_id  = "AllowExecutionFromFirehoseRust"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.log_transformer.function_name
  principal     = "firehose.amazonaws.com"
  source_arn    = aws_kinesis_firehose_delivery_stream.rust_app_logs.arn
}

resource "aws_lambda_permission" "allow_firehose_python" {
  statement_id  = "AllowExecutionFromFirehosePython"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.log_transformer.function_name
  principal     = "firehose.amazonaws.com"
  source_arn    = aws_kinesis_firehose_delivery_stream.python_app_logs.arn
}

resource "aws_lambda_permission" "allow_firehose_log_generator" {
  statement_id  = "AllowExecutionFromFirehoseLogGen"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.log_transformer.function_name
  principal     = "firehose.amazonaws.com"
  source_arn    = aws_kinesis_firehose_delivery_stream.log_generator_logs.arn
}