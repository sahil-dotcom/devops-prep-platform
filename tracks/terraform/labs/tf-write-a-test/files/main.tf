# How the team uses the module. Nothing here is applied in this Lab: your tests create and destroy their own bucket.
module "reports" {
  source = "./modules/bucket"
  name   = "tftrack-reports-${var.suffix}"
}
