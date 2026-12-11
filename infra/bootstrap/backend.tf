# After the first apply the bootstrap state lives in the S3 bucket it created.
# bucket / region are passed with -backend-config (see scripts/bootstrap.sh).
terraform {
  backend "s3" {
    key          = "bootstrap.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
