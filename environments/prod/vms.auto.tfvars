vms = {
  "prod-web-01" = {
    guest_type = "linux"
    num_cpus   = 4
    memory_mb  = 16384
    networks   = [{ ipv4_address = "10.30.10.21" }]
  }

  "prod-web-02" = {
    guest_type = "linux"
    num_cpus   = 4
    memory_mb  = 16384
    datastore  = "prod-datastore-02" # spread across datastores
    networks   = [{ ipv4_address = "10.30.10.22" }]
  }

  "prod-win22-01" = {
    guest_type      = "windows"
    num_cpus        = 8
    memory_mb       = 32768
    os_disk_size_gb = 120
    networks        = [{ ipv4_address = "10.30.10.31" }]
    additional_disks = [
      { label = "data-disk-1", size_gb = 500, unit_number = 1 },
      { label = "data-disk-2", size_gb = 500, unit_number = 2 },
    ]
  }
}
