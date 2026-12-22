terraform {
  required_version = "~> 1.12" # 1.12 or later, below 2.0; matches the Mac

  required_providers {
    nutanix = {
      source  = "nutanix/nutanix"
      version = "~> 2.5" # 2.5 or later, below 3.0; the lock file pins the exact build
    }
  }

  # State lives in the uprightlab-tofu bucket on rick (QuObjects). Credentials come from
  # AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY, supplied by 1Password at run time.
  backend "s3" {
    bucket = "uprightlab-tofu"
    key    = "nova-bootstrap/terraform.tfstate"
    region = "us-east-1" # required by the backend; QuObjects ignores it

    endpoints = {
      s3 = "https://rick.lab.uprightlab.com:8010"
    }
    use_path_style = true # https://host/bucket, not https://bucket.host
    use_lockfile   = true # lock via a .tflock object in the bucket (if QuObjects supports it)
    insecure       = true # rick still has QNAP's expired self-signed certificate

    # QuObjects isn't AWS: skip the checks that call AWS-only services
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }

  # Encrypt state and plan files before they leave this machine
  encryption {
    key_provider "pbkdf2" "passphrase" {
      passphrase = var.state_passphrase
    }
    method "aes_gcm" "default" {
      keys = key_provider.pbkdf2.passphrase
    }
    state {
      method   = method.aes_gcm.default
      enforced = true # refuse to write unencrypted state
    }
    plan {
      method   = method.aes_gcm.default
      enforced = true
    }
  }
}

variable "state_passphrase" {
  description = "Passphrase for state encryption (from 1Password, via TF_VAR_state_passphrase)"
  type        = string
  sensitive   = true
}
