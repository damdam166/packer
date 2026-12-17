# packer

My packer images.

Provider: Proxmox
Date: 20261217

## Description

Some generic images.
The `ubuntu-desktop-1` seems to work but I never tested it.

## Usage

This repository is overfitted on me.
You will need to change at least this:

- user: c4pt41nr3x
- ssh folder: `../ssh/`

Then change the credentials:

```bash
cd packer/
cp credentials.template.pkr.hcl credentials.pkr.hcl
# It will probably need a user within a group with the right permissions.
```

## Basic commands

Let's use Packer:

```bash
cd packer/
packer fmt */**
packer init \
    -var-file=credentials.pkr.hcl \
    -var-file=environments/vm-sandbox.pkr.hcl \
    409-ubuntu-server-1/409-ubuntu-server-1.pkr.hcl
```

### Sources

- Christian Lempa on Youtube, the goat

- https://www.uncommonengineer.com/docs/engineer/LAB/proxmox-packer-vm/

- https://www.virtualizationhowto.com/2026/04/i-use-packer-to-automate-ubuntu-server-26-04-on-proxmox-and-it-saves-me-hours/

- https://github.com/ajschroeder/proxmox-packer-examples/tree/main

- https://gitlab.com/m0x2A/iac-templates/-/blob/main/Packer/variables.auto.pkrvars.hcl?ref_type=heads

- https://devlog.brittg.com/posts/homelab-part-1-proxmox/

### A final word

1. Need only Packer for creating the ansible user.

2. Better use terraform(opentofu) + ansible.

3. The worst in all of that are always the boot commands...

### EOF
