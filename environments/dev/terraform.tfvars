# Non-secret settings for dev. Secrets come from TF_VAR_* environment variables.
environment = "dev"

vsphere_server       = "vcenter-dev.example.local"
allow_unverified_ssl = true

datacenter = "DC-Pune"
cluster    = "Dev-Cluster"
datastore  = "dev-datastore-01"
network    = "VLAN-Dev"

linux_template   = "tmpl-ubuntu-2204"
windows_template = "tmpl-win2022"
folder           = "Dev"

ipv4_gateway = "10.10.10.1"
dns_servers  = ["10.10.10.10", "10.10.10.11"]
domain       = "dev.example.local"
