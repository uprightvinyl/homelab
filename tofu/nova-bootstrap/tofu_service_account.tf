# Service account OpenTofu uses for routine work (tofu/nova). Its API key is created by hand in
# Prism Central and stored in 1Password, so it never appears in state.
module "tofu_service_account" {
  source = "../modules/prism-service-account"

  name        = "tofu"
  description = "OpenTofu automation (managed by tofu/nova-bootstrap)"
  role_ext_id = data.nutanix_roles_v2.prism_admin.roles[0].ext_id
}

output "tofu_service_account_id" {
  description = "ext_id of the tofu service account"
  value       = module.tofu_service_account.ext_id
}
