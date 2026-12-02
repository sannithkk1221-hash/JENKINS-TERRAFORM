# ---------- lookups ----------
data "vsphere_datacenter" "dc" {
  name = var.datacenter
}

data "vsphere_compute_cluster" "cluster" {
  name          = var.cluster
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_resource_pool" "pool" {
  count         = var.resource_pool == null ? 0 : 1
  name          = var.resource_pool
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_datastore" "ds" {
  name          = var.datastore
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_network" "nic" {
  for_each      = { for i, n in var.networks : tostring(i) => n.network }
  name          = each.value
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_virtual_machine" "template" {
  name          = var.template
  datacenter_id = data.vsphere_datacenter.dc.id
}

locals {
  is_windows = var.guest_type == "windows"
  nics       = { for i, n in var.networks : tostring(i) => n }
  tmpl       = data.vsphere_virtual_machine.template

  resource_pool_id = (
    var.resource_pool == null
    ? data.vsphere_compute_cluster.cluster.resource_pool_id
    : data.vsphere_resource_pool.pool[0].id
  )
}

# ---------- VM ----------
resource "vsphere_virtual_machine" "this" {
  name             = var.name
  annotation       = var.annotation
  folder           = var.folder
  resource_pool_id = local.resource_pool_id
  datastore_id     = data.vsphere_datastore.ds.id

  num_cpus               = var.num_cpus
  memory                 = var.memory_mb
  cpu_hot_add_enabled    = var.cpu_hot_add
  memory_hot_add_enabled = var.mem_hot_add

  guest_id  = local.tmpl.guest_id
  firmware  = local.tmpl.firmware
  scsi_type = local.tmpl.scsi_type

  wait_for_guest_net_timeout = var.wait_for_guest_net_timeout

  dynamic "network_interface" {
    for_each = local.nics
    content {
      network_id   = data.vsphere_network.nic[network_interface.key].id
      adapter_type = local.tmpl.network_interface_types[0]
    }
  }

  disk {
    label            = "disk0"
    unit_number      = 0
    size             = var.os_disk_size_gb == null ? local.tmpl.disks[0].size : max(var.os_disk_size_gb, local.tmpl.disks[0].size)
    thin_provisioned = local.tmpl.disks[0].thin_provisioned
    eagerly_scrub    = local.tmpl.disks[0].eagerly_scrub
  }

  dynamic "disk" {
    for_each = { for d in var.additional_disks : d.label => d }
    content {
      label            = disk.value.label
      unit_number      = disk.value.unit_number
      size             = disk.value.size_gb
      thin_provisioned = disk.value.thin_provisioned
      keep_on_remove   = disk.value.keep_on_remove
    }
  }

  clone {
    template_uuid = local.tmpl.id

    customize {
      timeout = 20

      dynamic "linux_options" {
        for_each = local.is_windows ? [] : [1]
        content {
          host_name    = var.name
          domain       = var.domain
          hw_clock_utc = true
          time_zone    = var.linux_time_zone
        }
      }

      dynamic "windows_options" {
        for_each = local.is_windows ? [1] : []
        content {
          computer_name         = var.name
          admin_password        = var.admin_password
          time_zone             = var.time_zone
          # No domain join in this repo: Windows VMs boot into a workgroup.
          workgroup = var.workgroup
        }
      }

      dynamic "network_interface" {
        for_each = local.nics
        content {
          ipv4_address = network_interface.value.ipv4_address
          ipv4_netmask = network_interface.value.ipv4_address == null ? null : network_interface.value.ipv4_netmask
        }
      }

      ipv4_gateway    = var.ipv4_gateway
      dns_server_list = var.dns_servers
    }
  }

  lifecycle {
    ignore_changes = [clone[0].template_uuid]

    precondition {
      condition     = !local.is_windows || var.admin_password != null
      error_message = "admin_password is required for Windows guests."
    }
  }
}
