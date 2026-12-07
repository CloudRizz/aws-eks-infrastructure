# Export controller IAM role ARNs
output "controller_role_arns" {
  description = "IAM role ARNs for platform controllers"

  value = {
    for name, role in aws_iam_role.controllers :
    name => role.arn
  }
}
