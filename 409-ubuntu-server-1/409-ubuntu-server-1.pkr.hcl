# ---------------------------------------------------------------------------
# 409-ubuntu-server-1 - Ubuntu 26.10 (Stonking Stringray)
# ---------------------------------------------------------------------------

packer {
  required_plugins {
    proxmox = {
      version = ">= 1.1.1"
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

variable "proxmox_storage" {
  type    = string
  default = "pve-01-main-zfs"
}

variable "proxmox_vm_tags" {
  type    = string
  default = "ubuntu26.10;default;template"
}

variable "proxmox_vm_id" {
  type    = string
  default = "409"
}

variable "proxmox_vm_name" {
  type    = string
  default = "ubuntu-server-2610-template"
}

variable "proxmox_vm_template_name" {
  type    = string
  default = "ubuntu-server-2610"
}

variable "proxmox_vm_cores" {
  type    = string
  default = "2"
}

variable "proxmox_cpu_type" {
  type    = string
  default = "kvm64"
}

variable "proxmox_memory" {
  type    = string
  default = "4096"
}

variable "proxmox_disk_size" {
  type    = string
  default = "10G"
}

variable "http_ip" {
  type        = string
  default     = "10.1.149.27" #Needed if you have multiple IPs on your packer machine or need to hard set the IP it will connect to for the Packer server
  description = "IP address to bind the HTTP server for cloud-init"
}

variable "base_iso_file" {
  type    = string
  default = "server-data2:iso/ubuntu-26.10-live-server-amd64.iso"
}

variable "base_iso_file_checksum" {
  type    = string
  default = "sha256:c8e9d797f718404bdb1e282f8466fe6f5f2e9f03c814bdf11b31326d45200929"
}

# ---------------------------------------------------------------------------

source "proxmox-iso" "ubuntu-server-1" {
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
  task_timeout = "10m" # RM the task once done.
  template_name = join("-", [
    "${var.proxmox_vm_template_name}",
    formatdate("YYYYMMDD-hhmm", timestamp()),
  ])

  # VM OS Settings
  boot_iso {
    iso_file = var.base_iso_file
    # iso_url          = "https://www.releases.ubuntu.com/stonking/ubuntu-26.10-live-server-amd64.iso"
    iso_checksum     = var.base_iso_file_checksum
    iso_storage_pool = "local"
  }

  # VM System Settings
  qemu_agent = true

  # VM Hard Disk Settings
  scsi_controller = "virtio-scsi-pci"
  disks {
    disk_size = var.proxmox_disk_size
    # format       = "qcow2"
    storage_pool = var.proxmox_storage
    # storage_pool_type = "lvm"
    type = "virtio"
  }

  # VM Network Settings
  network_adapters {
    model    = "virtio"
    bridge   = "vmbr0"
    firewall = "false"
    vlan_tag = "10"
  }

  # VM CPU and Memory Settings
  memory   = var.proxmox_memory
  cores    = var.proxmox_vm_cores
  cpu_type = var.proxmox_cpu_type
  sockets  = "1"
  os       = "l26"

  # VM Cloud-Init Settings
  cloud_init              = true
  cloud_init_storage_pool = "local-lvm"

  # PACKER Autoinstall Settings
  http_directory    = "http"
  http_bind_address = var.http_ip
  # (Optional) Bind IP Address and Port
  http_port_min = 8802
  http_port_max = 8802

  # PACKER Boot Commands
  boot_command = [
    "c<wait>",
    "linux /casper/vmlinuz --- autoinstall ds='nocloud-net;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}'<enter><wait5s>",
    "initrd /casper/initrd<enter><wait>",
    "boot<enter><wait>"
  ]
  boot      = "c"
  boot_wait = "5s"

  # SSH Settings
  ssh_username         = "c4pt41nr3x"
  ssh_private_key_file = "../ssh/VMs/id_ed25519_VMs"
  ssh_timeout          = "25m"
}

# ---------------------------------------------------------------------------

build {
  name = "ubuntu-server-1"
  sources = [
    "source.proxmox-iso.ubuntu-server-1",
  ]

  # Clean up the machine for cloud-init
  provisioner "shell" {
    inline = [
      "while [ ! -f /var/lib/cloud/instance/boot-finished ]; do echo 'Waiting for cloud-init...'; sleep 1; done",
      "sudo rm /etc/ssh/ssh_host_*",
      "sudo truncate -s 0 /etc/machine-id",
      "sudo apt -y autoremove --purge",
      "sudo apt -y clean",
      "sudo apt -y autoclean",
      "sudo cloud-init clean",
      "sudo rm -f /etc/cloud/cloud.cfg.d/subiquity-disable-cloudinit-networking.cfg",
      "sudo sync"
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

  provisioner "shell" {
    inline = ["sudo rm -f /etc/sudoers.d/90-cloud-init-users"]
  }
}

# ---------------------------------------------------------------------------

