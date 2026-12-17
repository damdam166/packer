# ---------------------------------------------------------------------------
# 609-debian13-desktop-1 - Debian 13 (Trixie)
# ---------------------------------------------------------------------------
packer {
  required_version = ">= 1.11.2"
  required_plugins {
    proxmox = {
      version = ">= 1.1.8"
      source  = "github.com/hashicorp/proxmox"
    }
  }
}

# ---------------------------------------------------------------------------

variable "proxmox_api_url" {
  type    = string
  default = "http://0.0.0.0:8006/api2/json"
}

variable "proxmox_api_token_id" {
  type    = string
  default = "provisioning@pam!packer-token"
}

variable "proxmox_api_token_secret" {
  type      = string
  sensitive = true
}

variable "proxmox_insecure_skip_tls_verify" {
  type    = bool
  default = true
}

variable "proxmox_node" {
  type    = string
  default = "pve-01"
}

variable "proxmox_vm_tags" {
  type    = string
  default = "debian13;default;template"
}

variable "proxmox_storage" {
  type    = string
  default = "pve-01-main-zfs"
}

variable "proxmox_vm_id" {
  type    = string
  default = "510"
}

variable "proxmox_vm_name" {
  type    = string
  default = "debian13-desktop-131-template"
}

variable "proxmox_vm_template_name" {
  type    = string
  default = "debian13-desktop-131"
}

variable "proxmox_vm_cores" {
  type    = string
  default = "4"
}

variable "proxmox_cpu_type" {
  type    = string
  default = "kvm64"
}

variable "proxmox_vm_disk_size" {
  type    = string
  default = "60G"
}

variable "http_ip" {
  type    = string
  default = "10.1.149.27"
}

variable "base_iso_file" {
  type    = string
  default = "server-data2:iso/debian-13.0.0-amd64-netinst.iso"
}

variable "base_iso_file_checksum" {
  type    = string
  default = "sha256:..." # Replace with actual checksum
}

# ---------------------------------------------------------------------------

locals {
  boot_console        = "ttyS0"
  data_source_command = "preseed-url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg"
}

source "proxmox-iso" "debian13-desktop-1" {
  # Proxmox Connection Settings
  proxmox_url              = var.proxmox_api_url
  username                 = var.proxmox_api_token_id
  token                    = var.proxmox_api_token_secret
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify

  # VM General Settings
  node         = var.proxmox_node
  tags         = var.proxmox_vm_tags
  vm_id        = var.proxmox_vm_id
  vm_name      = var.proxmox_vm_name
  task_timeout = "15m"
  template_name = join("-", [
    "${var.proxmox_vm_template_name}",
    formatdate("YYYYMMDD-hhmm", timestamp()),
  ])

  # VM OS Settings
  boot_iso {
    iso_file         = var.base_iso_file
    iso_checksum     = var.base_iso_file_checksum
    iso_storage_pool = "local"
  }

  # VM System Settings
  qemu_agent = true

  # VM Hard Disk Settings
  scsi_controller = "virtio-scsi-pci"
  disks {
    disk_size    = var.proxmox_vm_disk_size
    storage_pool = var.proxmox_storage
    type         = "virtio"
  }

  # VM Network Settings
  network_adapters {
    model    = "virtio"
    bridge   = "vmbr0"
    firewall = "false"
  }

  # VM CPU and Memory Settings
  memory   = "8096"
  cores    = var.proxmox_vm_cores
  cpu_type = var.proxmox_cpu_type
  sockets  = "1"
  os       = "l26"

  # VM Cloud-Init Settings
  cloud_init              = true
  cloud_init_storage_pool = "local-lvm"

  # PACKER Autoinstall Settings
  http_directory    = "./http"
  http_bind_address = var.http_ip
  http_port_min     = 8802
  http_port_max     = 8802

  # PACKER Boot Commands
  boot_command = [
    "<esc><wait>",
    "auto url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg<enter>"
  ]

  boot      = "c"
  boot_wait = "5s"

  # SSH Settings
  ssh_username         = "c4pt41nr3x"
  ssh_private_key_file = "./ssh/id_ed25519"
  ssh_timeout          = "25m"
}

# ---------------------------------------------------------------------------

build {
  name = "debian13-desktop-1"
  sources = [
    "source.proxmox-iso.debian13-desktop-1",
  ]

  # Install cloud-init
  provisioner "shell" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y cloud-init",
    ]
  }

  # Create Cloud-Init Config File to Disable the Default User
  provisioner "shell" {
    inline = [
      "sudo bash -c 'cat <<EOF > /etc/cloud/cloud.cfg.d/98-disable-default-user.cfg\nsystem_info:\n  default_user: ~\nEOF'"
    ]
  }

  # Clean up the VM before Finalizing the Template
  provisioner "shell" {
    inline = [
      "sudo rm /etc/ssh/ssh_host_*",        # Remove SSH host keys for new generation by cloud-init
      "sudo truncate -s 0 /etc/machine-id", # Clear machine-id for uniqueness
      "sudo apt -y autoremove --purge",     # Clean up unnecessary packages
      "sudo apt -y clean",                  # Clean apt cache
      "sudo apt -y autoclean",              # Clean apt cache
      "sudo cloud-init clean",              # Clean cloud-init state for template use
      "sudo sync"                           # Ensure all file operations are synced
    ]
  }

  # Provisioning the VM template for cloud-init integration
  provisioner "file" {
    source      = "files/99-pve.cfg"
    destination = "/tmp/99-pve.cfg"
  }

  provisioner "shell" {
    inline = ["sudo cp /tmp/99-pve.cfg /etc/cloud/cloud.cfg.d/99-pve.cfg"]
  }
}
