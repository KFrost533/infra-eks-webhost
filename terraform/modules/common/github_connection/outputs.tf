output "arn" {
  description = "GitHub CodeConnections connection ARN."
  value       = data.aws_codestarconnections_connection.github.arn
}
