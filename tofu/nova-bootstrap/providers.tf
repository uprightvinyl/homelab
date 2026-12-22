# Prism Central. Credentials come from NUTANIX_USERNAME / NUTANIX_PASSWORD (admin, via .env.op)
provider "nutanix" {
  endpoint = "pc.lab.uprightlab.com"
  port     = 9440
  insecure = true # PC still has Nutanix's default self-signed certificate (prism.nutanix.local)
}
