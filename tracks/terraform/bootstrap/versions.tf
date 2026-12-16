terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  # Local state on purpose: this runs once from the Learner's host, with admin rights,
  # and creates the state bucket that every Lab uses. Keep terraform.tfstate.
}

provider "aws" {
  region = var.region
  default_tags {
    # Not "Track": the startup sweep deletes Track-tagged resources, and must never touch these.
    tags = { Project = "tftrack-bootstrap" }
  }
}
