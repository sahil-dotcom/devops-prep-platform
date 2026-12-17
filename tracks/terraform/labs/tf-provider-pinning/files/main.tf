# A release name for the next deploy. Nothing here calls AWS: this Lab is about versions.tf and the lock file.
resource "random_pet" "release" {
  length = 2
}

output "release" {
  value = random_pet.release.id
}
