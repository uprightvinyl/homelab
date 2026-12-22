# uprightlab — OpenTofu

OpenTofu manages Prism Central's configuration for the nova cluster. See docs/decisions.md for the reasoning.

## Layout

| Folder | Runs as | Manages | State key |
|--------|---------|---------|-----------|
| `nova-bootstrap/` | Prism Central `admin` | The `tofu` service account and its authorization policy | `nova-bootstrap/terraform.tfstate` |
| `nova/` | The `tofu` service account (API key) | Subnets, and later VMs | `nova/terraform.tfstate` |
| `modules/prism-service-account/` | — | Reusable: a service account and the policy giving it a role | — |

`nova-bootstrap` is applied rarely: only to add or change service accounts. Everything routine happens in `nova`.

## State

State lives in the `uprightlab-tofu` bucket on rick (QuObjects, `https://rick.lab.uprightlab.com:8010`, in the `objects` shared folder). The bucket keeps 50 previous versions of each file, OpenTofu encrypts the state and plan files with a passphrase before uploading them, and a `.tflock` object in the bucket stops two runs overlapping. The backend skips certificate checks (`insecure = true`) while rick has QNAP's expired self-signed certificate.

Without the passphrase the state can't be read, so it must stay in 1Password. Never rename the `passphrase` key provider or `default` method in `versions.tf`: the encrypted state records those names.

## Running it

Credentials come from 1Password at run time. Each folder's `.env.op` holds only `op://` references, so it is committed; `op run` reads the values (after Touch ID) and passes them to that one command as environment variables. The 1Password CLI's app integration must be on (see bootstrap/workstation/setup.md).

From inside a folder:

```bash
op run --env-file=.env.op -- tofu init
op run --env-file=.env.op -- tofu plan -out=change.tfplan
op run --env-file=.env.op -- tofu apply change.tfplan
```

Saving the plan with `-out` means the apply does exactly what was reviewed. Plan files are git-ignored. After an apply, run `tofu plan` again: it should say "No changes".

1Password masks any injected secret that appears in the output, so the Prism Central admin username (`admin`) shows as `<concealed by 1Password>`, for example in `prism_admin_role_id`.

## The tofu service account's API key

The key is created by hand, so it never appears in state: Prism Central → Admin Center → IAM Identities → Service Accounts → tofu → Manage Keys → Add Keys. Copy it straight into 1Password as "Prism Central - tofu api key" (Prism Central only shows it once). The current key expires on 30 November 2027, deliberately clear of the holidays; it can be extended for a year in Prism Central, or rotated. To rotate it, add a new key, update the 1Password item, check a `tofu plan` in `nova/`, then delete the old key.

## Gotchas

- **`prevent_destroy`** is set on the service accounts, their policies and `vlan10-mgmt` (Prism Central runs on it). Tofu refuses any plan that would delete them; remove the line deliberately first.
- **Authorization policy descriptions** can't contain `< > ; ( ) & + % / \ " ``. Prism Central rejects them at apply time, not plan time.
- **No NTP on basic IP pools.** A subnet's `ntp_servers` DHCP option is accepted but not stored unless Flow Virtual Networking is used, so it shows as a change on every plan.
- **Managed subnets are keyed by name** (`nutanix_subnet_v2.managed["vlan20-k8s"]`): renaming a key in `subnets.tf` deletes and recreates that subnet unless a `moved` block is added.
- **Importing existing resources:** add an `import` block, run `tofu plan -generate-config-out=generated.tf`, trim the generated code to the settings that matter, and plan until it shows "1 to import, 0 to change" before applying. Remove the `import` block afterwards.
- **Images added from signed or expiring links** (e.g. the Nutanix portal) keep the full signed link in their source, which shows in generated code, plans and the encrypted state. Import them with no `source` in the code and `ignore_changes = [source]`, record the unsigned path in a comment, and delete `generated.tf` rather than committing it. Prism Central's image list doesn't include sources, but reading a single image does.
- **"Disabled Providers: foundation, ndb"** on every run is harmless: the provider also covers Foundation and NDB, which aren't configured.
