# Prism Central, as the tofu service account. The API key comes from NUTANIX_API_KEY (via .env.op)
provider "nutanix" {
  endpoint = "pc.lab.uprightlab.com"
  port     = 9440
  insecure = true # PC still has Nutanix's default self-signed certificate (prism.nutanix.local)
}
