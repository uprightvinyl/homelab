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
