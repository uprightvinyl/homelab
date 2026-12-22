# Read-only lookups: nothing here creates or changes anything in Prism Central

# The nova cluster. Subnets belong to a cluster, so they need its ext_id
data "nutanix_clusters_v2" "nova" {
  filter = "name eq 'nova'"
}

locals {
  nova_cluster_id = data.nutanix_clusters_v2.nova.cluster_entities[0].ext_id
}

output "nova_cluster_id" {
  value = local.nova_cluster_id
}
