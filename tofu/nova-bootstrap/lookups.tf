# Read-only lookups: nothing here creates or changes anything in Prism Central

# The built-in role the tofu service account will be given
data "nutanix_roles_v2" "prism_admin" {
  filter = "displayName eq 'Prism Admin'"
}

output "prism_admin_role_id" {
  description = "ext_id of the Prism Admin role"
  value       = data.nutanix_roles_v2.prism_admin.roles[0].ext_id
}
