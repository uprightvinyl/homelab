# A Prism Central service account and the authorization policy that gives it a role.
# Service accounts have no password or GUI login; they authenticate with API keys, which are
# created by hand in Prism Central and stored in 1Password, so keys never appear in state.

resource "nutanix_users_v2" "this" {
  username    = var.name
  user_type   = "SERVICE_ACCOUNT"
  description = var.description
  email_id    = coalesce(var.email, "${var.name}@lab.uprightlab.com")

  lifecycle {
    prevent_destroy = true # other automation depends on these accounts; remove this deliberately to delete one
  }
}

resource "nutanix_authorization_policy_v2" "this" {
  display_name              = "${var.name}-service-account"
  description               = "Role for the ${var.name} service account, managed by OpenTofu" # PC rejects < > ; ( ) & + % / \ " ` here
  role                      = var.role_ext_id
  authorization_policy_type = "USER_DEFINED"

  # Who: this service account
  identities {
    reserved = jsonencode({ user = { uuid = { anyof = [nutanix_users_v2.this.ext_id] } } })
  }

  # Over what: var.entities (everything, by default)
  entities {
    reserved = jsonencode(var.entities)
  }

  lifecycle {
    prevent_destroy = true
  }
}
