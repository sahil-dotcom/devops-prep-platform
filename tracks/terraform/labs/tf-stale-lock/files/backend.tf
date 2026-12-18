terraform {
  # The team's remote state, with S3's own lock file. setup.sh gave terraform init this Attempt's bucket and key (-backend-config).
  backend "s3" {
    use_lockfile = true
  }
}
