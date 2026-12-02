environment = "prod"

vsphere_server       = "vcenter-prod.example.local"
allow_unverified_ssl = false

datacenter = "DC-Pune"
cluster    = "Prod-Cluster"
datastore  = "prod-datastore-01"
network    = "VLAN-Prod"

linux_template   = "tmpl-ubuntu-2204"
windows_template = "tmpl-win2022"
folder           = "Prod"

ipv4_gateway = "10.30.10.1"
dns_servers  = ["10.30.10.10", "10.30.10.11"]
domain       = "corp.example.local"
