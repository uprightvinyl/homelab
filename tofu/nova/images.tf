# VM images in Prism Central.
#
# Images added from expiring links (such as the Nutanix portal's signed download links) are
# imported with no source in the code and `ignore_changes = [source]`: the link can't recreate
# them once expired, and signed links shouldn't be committed. New images should use a public,
# versioned URL with a checksum.

# NKP's pre-built node image for NKP v2.19.1 (Ubuntu 22.04, CIS/STIG hardened, FIPS, GPU).
# Added in Prism Central from a signed Nutanix portal link (since expired), for
#   https://download.nutanix.com/downloads/nkp-os/v2.19.1/nkp-ubuntu-22.04-release-cis-stig-fips-gpu-1.36.2-20261027110726.qcow2
# To recreate it, get a fresh link from the portal's NKP downloads. Imported in December 2026.
# NKP refers to the image by name, so the name must not change.

resource "nutanix_images_v2" "nkp_ubuntu_2204" {
  name                     = "nkp-ubuntu-22.04-release-cis-stig-fips-gpu-1.36.2-20261027110726"
  type                     = "DISK_IMAGE"
  cluster_location_ext_ids = [local.nova_cluster_id]

  lifecycle {
    ignore_changes  = [source]
    prevent_destroy = true # a 30 GiB portal download to replace
  }
}

# Ubuntu 24.04 LTS server cloud image, for general-purpose VMs (bastion, later Harbor).
# Uses a dated release URL so the source never changes under us. To update, add a new
# resource with the new date, move VMs across, then remove the old one.
# Checksum from https://cloud-images.ubuntu.com/releases/noble/release-20261213/SHA256SUMS

resource "nutanix_images_v2" "ubuntu_2404_20261213" {
  name                     = "ubuntu-24.04-server-cloudimg-amd64-20261213"
  description              = "Ubuntu 24.04 LTS cloud image, release 20261213"
  type                     = "DISK_IMAGE"
  cluster_location_ext_ids = [local.nova_cluster_id]

  source {
    url_source {
      url = "https://cloud-images.ubuntu.com/releases/noble/release-20261213/ubuntu-24.04-server-cloudimg-amd64.img"
    }
  }

  checksum {
    hex_digest  = "ce8aacfc51dca2628edf87901336f21d0443bb9961d8523e727f33d76c2c77e2"
    object_type = "sha256"
  }

  lifecycle {
    prevent_destroy = true
  }
}
