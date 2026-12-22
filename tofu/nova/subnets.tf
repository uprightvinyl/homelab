# AHV subnets on the nova cluster. All are VLAN subnets on vs0, AHV's default virtual switch
# (bridge br0), whose uplink is nova01's trunk on bandee gi3 (native VLAN 10; 4, 20 and 30 tagged).

locals {
  vs0_id = "651f65bd-de3a-4434-bf57-ea401d122a15" # virtual switch vs0
}

# Management (VLAN 10). Created by hand when Prism Central was deployed, and imported in
# December 2026. Unmanaged: no IP pool, as everything on it has a static address
resource "nutanix_subnet_v2" "vlan10_mgmt" {
  name                     = "vlan10-mgmt"
  subnet_type              = "VLAN"
  network_id               = 0 # untagged: VLAN 10 is the trunk's native VLAN
  cluster_reference        = local.nova_cluster_id
  virtual_switch_reference = local.vs0_id

  lifecycle {
    prevent_destroy = true # Prism Central runs on this subnet
  }
}

# Kubernetes (VLAN 20) and workloads (VLAN 30): tagged on the trunk, with Nutanix-managed IP
# address pools. AHV hands out .100–.199 to VMs on these subnets; .2–.99 stay free for static
# addresses (meta is 10.0.20.10) and the gateway (.1) is bandee.
# Each subnet is keyed by its name in state, so renaming a key recreates that subnet (use a moved block).
locals {
  managed_subnets = {
    "vlan20-k8s"       = { vlan = 20, prefix = "10.0.20" }
    "vlan30-workloads" = { vlan = 30, prefix = "10.0.30" }
  }
}

resource "nutanix_subnet_v2" "managed" {
  for_each = local.managed_subnets

  name                     = each.key
  subnet_type              = "VLAN"
  network_id               = each.value.vlan
  cluster_reference        = local.nova_cluster_id
  virtual_switch_reference = local.vs0_id

  ip_config {
    ipv4 {
      ip_subnet {
        ip {
          value = "${each.value.prefix}.0"
        }
        prefix_length = 24
      }
      default_gateway_ip {
        value = "${each.value.prefix}.1" # bandee
      }
      pool_list {
        start_ip {
          value = "${each.value.prefix}.100"
        }
        end_ip {
          value = "${each.value.prefix}.199"
        }
      }
    }
  }

  dhcp_options {
    domain_name_servers {
      ipv4 {
        value = "10.0.10.10" # waddle (Pi-hole)
      }
    }
    # No ntp_servers: basic AHV IP pools don't store it (it's for Flow Virtual Networking), so it
    # showed as a change on every plan. VMs get waddle as their NTP source via cloud-init/Ansible
    domain_name    = "lab.uprightlab.com"
    search_domains = ["lab.uprightlab.com"]
  }
}
