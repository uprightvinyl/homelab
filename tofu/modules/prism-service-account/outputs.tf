output "ext_id" {
  description = "ext_id of the service account"
  value       = nutanix_users_v2.this.ext_id
}

output "authorization_policy_ext_id" {
  description = "ext_id of the service account's authorization policy"
  value       = nutanix_authorization_policy_v2.this.ext_id
}
