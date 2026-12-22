variable "name" {
  description = "Username of the service account, e.g. tofu"
  type        = string

  # The name is also used in the authorization policy's display name, which Prism Central validates strictly
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.name))
    error_message = "Use lower-case letters, digits and hyphens only, starting with a letter."
  }
}

variable "description" {
  description = "What the service account is for"
  type        = string
}

variable "email" {
  description = "Email address for the account (service accounts need one; it needn't be a real mailbox). Defaults to <name>@lab.uprightlab.com"
  type        = string
  default     = null
}

variable "role_ext_id" {
  description = "ext_id of the role to give the account (look it up with the nutanix_roles_v2 data source)"
  type        = string
}

variable "entities" {
  description = "Scope of the role, in Prism Central's authorization policy format. Defaults to every entity type and every entity"
  type        = any
  default     = { "*" = { "*" = { eq = "*" } } }
}
