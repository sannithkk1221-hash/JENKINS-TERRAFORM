# CURRENT: local state kept in a fixed folder on the Jenkins agent.
# The path is NOT written here: Jenkins passes it at init time
#   terraform init -backend-config="path=C:\terraform-state\test\terraform.tfstate"
# so every build and every manual run must use the same path.
terraform {
  backend "local" {}

  # LATER (S3): replace the block above with this, fill bucket/region, then migrate the state
  # (README: "Moving to S3 later"). Add the tfstate-s3 credential binding in the Jenkinsfile.
  #
  # backend "s3" {
  #   bucket       = "CHANGE-ME-tfstate-vmware"
  #   key          = "test/vsphere-vms.tfstate"
  #   region       = "us-east-1"
  #   use_lockfile = true      # Terraform >= 1.10
  #   # S3-compatible (MinIO/Ceph): endpoints = { s3 = "https://minio.example.local" }, use_path_style = true,
  #   # skip_credentials_validation = true, skip_requesting_account_id = true, skip_metadata_api_check = true
  # }
}
