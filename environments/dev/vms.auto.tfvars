# Add a VM = add one entry. Remove a VM = delete its entry.
# Anything you leave out falls back to the environment default in terraform.tfvars.
vms = {
  "dev-web-01" = {
    guest_type = "linux"
    num_cpus   = 2
    memory_mb  = 4096
    networks   = [{ ipv4_address = "10.10.10.21" }]
  }

  "dev-web-02" = {
    guest_type = "linux"
    num_cpus   = 2
    memory_mb  = 4096
    networks   = [{ ipv4_address = "10.10.10.22" }]
  }

  "dev-win22-01" = {
    guest_type      = "windows"
    num_cpus        = 4
    memory_mb       = 8192
    os_disk_size_gb = 100
    time_zone       = 190
    networks        = [{ ipv4_address = "10.10.10.31" }]
    additional_disks = [
      { label = "data-disk-1", size_gb = 100, unit_number = 1 },
      { label = "data-disk-2", size_gb = 100, unit_number = 2 },
    ]
  }
}
