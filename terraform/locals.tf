locals {
  # Generate a consistent resource naming prefix
  name_prefix = "${var.project_name}-${var.environment}"
}
