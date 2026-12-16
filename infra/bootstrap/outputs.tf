output "state_bucket_name" {
  description = "Name of the S3 bucket created for Terraform remote state."
  value       = aws_s3_bucket.tfstate.bucket
}

output "backend_hcl" {
  description = "Copy this content into infra/backend.hcl to initialize the main stack."
  value       = <<-EOT
    bucket       = "${aws_s3_bucket.tfstate.bucket}"
    key          = "${var.project_name}/terraform.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  EOT
}
