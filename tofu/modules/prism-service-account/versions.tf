# Modules must name their providers too, otherwise OpenTofu assumes hashicorp/nutanix.
# The calling folder sets the version and supplies the configured provider.
terraform {
  required_providers {
    nutanix = {
      source = "nutanix/nutanix"
    }
  }
}
