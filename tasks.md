# uprightlab — Tasks

## Current to-do

### Zigbee
- [ ] Move the thermostat to the garden office and check its link quality (add a mains Zigbee router there if it's weak)
- [ ] Watch the thermostat's battery (firmware 0.2.9 drains it), and update its firmware once Bosch's fix is in Zigbee2MQTT
- [ ] Deploy Home Assistant on waddle, once the devices are online
- [ ] Set up heater control with failsafes
- [ ] Mount the Zigbee dongle on a nearby wall (Blu Tack or a Velcro mount), so it's properly sited and not easily knocked out

### Nutanix
- [ ] Review the Cloudflare routes and apps, and decide what to expose for Nutanix access
- [ ] Manage the cluster's and Prism Central's name and NTP servers as code (confirm the CLI, Ansible or Terraform options), replacing the GUI changes
- [ ] Narrow the `tofu` service account's role from Prism Admin to what OpenTofu actually needs
- [ ] Extend or rotate the `tofu` service account's API key before it expires on 30 November 2027, keeping the expiry away from the holidays (see tofu/README.md)
- [ ] Set up lab-wide certificates (rick's QNAP certificate expired in March 2026, and Prism Central uses Nutanix's self-signed one), then remove `insecure = true` from the OpenTofu backend and provider
- [ ] Rebuild dede as a single-node Nutanix CE 2.1 cluster, registered to Prism Central
  - [x] Open it and confirm the M.2 2242 (B key) slot is present and free
  - [ ] Test-boot the CE 2.1 installer to see whether the i225 NIC is detected; if not, repeat the driver workaround from the earlier CE install and document it
  - [x] Order the drives: Integral 128GB M.2 2242 SATA and Integral V Series S 1TB 2.5" SATA (due by 27 December)
  - [ ] Check for anything worth keeping on the current Proxmox install, as installing CE wipes it
  - [ ] Fit the drives: the 128GB M.2 2242 for AHV boot and the 1TB 2.5" (replacing the Micron) for the cold tier; the Samsung 980 stays as the CVM disk
  - [ ] Update the NUC's BIOS, install CE and register the cluster to Prism Central
  - [ ] Run Harbor on it, and the NKP bastion too if meta turns out to be too slow
- [ ] Once NKP is running, use its observability stack to monitor the lab hosts (node and SMART exporters on meta and waddle, SNMP for bandee, coo and rick), with alerts sent to a phone and a separate check on waddle that NKP itself is up; check which parts the licence tier includes first

### waddle
- [ ] Set up a backup of waddle's SD card (including the Zigbee2MQTT data folder, which holds the network key)
- [ ] Tighten the permissions on Zigbee2MQTT's configuration.yaml, which any user on waddle can read
- [ ] Pin the Semaphore image before ansible-core 2.23
- [ ] Deploy OpenBao on waddle once the SD card backup is in place (Raft storage with snapshots to rick, unseal keys in 1Password), then use it for lab certificates (PKI), OpenTofu state encryption (Transit) and, once NKP is running, Flux's secrets (External Secrets Operator); see docs/decisions.md

### meta
- [ ] Repurpose meta as the always-on Claude Code host, and try it as the NKP bastion (fall back to a VM if it's too slow)
  - [ ] Check its battery for swelling, then power it on and check its health and disk space
  - [ ] Move it to VLAN 10 as `10.0.10.12`: meta's own IP first, then bandee gi9, then the Pi-hole record
  - [ ] Install Claude Code, tmux and Docker 27.4.0
  - [ ] Update the docs for its new role (it's no longer the Kubernetes control plane)

### Network
- [ ] Build the jump box and add its break-glass NAT rules
- [ ] Move the Mac's SSH keys into 1Password (personal keys served by its SSH agent, Semaphore's keys stored only); test bandee's ssh-rsa first, point ansible.cfg at `id_ed25519.pub`, then remove the private key files

### Clean-up
- [ ] Delete the old OPNsense VM from dede when it's re-added (by hand in Proxmox, as the OpenTofu state is gone)
- [ ] Fix the remaining Australian settings (meta cloud-init, Proxmox answer files)
- [ ] Decide on the `ubuntu-26.04.1-desktop-amd64.iso` image in Prism Central, added for a desktop jump box that's no longer planned: delete it, or import it into OpenTofu with its public Ubuntu URL
- [ ] Revisit the milestones and "Items to Scheduled" below, which predate coo, Nutanix and kirby's retirement (e.g. Milestone 3 is built around OPNsense)

## Milestone 0 — Preparation

This milestone prepares the MacBook so it is able to complete the rest of the lab build.

- [x] Clone Git repository to MacBook
- [x] Generate workstation key for SSH usage and update code with public key.
- [x] Install pre-requisites tools using brew and brewfile (Ansible, rpi-imager etc)
- [x] Add static routes to MacBook

## Milestone 1 — Foundation

Setup foundational infrastructure including the core switch and Raspberry Pi (waddle). waddle runs DNS and DHCP for the lab. waddle ensures every other host gets a predictable hostname and IP.

### Stage 1a — Switch bootstrap

More info on the exact steps can be found here: [network/bandee/setup.md](network/bandee/setup.md)

- [x] Configure management interface and uplink to Eero via UI (VLAN 4).
- [x] Configure management VLAN 10
- [x] Configure 1 x access port for waddle, using VLAN 10.
- [x] Configure inter-vlan routing

### Stage 1b — Pi bootstrap
- [x] Flash SD card with Raspberry Pi OS and add cloud init files
- [x] Build waddle using SD card, confirm network availability
- [x] Write Docker Compose file for waddle
- [x] Run playbook from workstation to deploy Docker, Pi-hole and Semaphore via Docker Compose using Ansible
- [x] Configure Cloudflare for remote access to waddle and remove static routes from Macbook

### Stage 1c — Semaphore bootstrap & Initial GitOps

- [x] Configure Semaphore — connect to GitHub repo and add service key
- [x] Add lab host static DNS records to Pi-hole via Ansible
- [x] Use Ansible playbook to complete configuration of switch (additional VLANs, trunk ports, inter VLAN routing etc).

## Milestone 2 — Compute

Get the compute hardware built and moved into the lab. That covers the two beefy machines, ex-gaming kerbside found PC (kirby) and the existing homelab compute (dede), and the Dell XPS laptop. OS installed, and ready for config using ansible from Semaphore.

### Stage 2a — Kirby build
- [x] Relocate node to homelab
- [x] Build Proxmox install media and answer file
- [x] Install Proxmox
- [x] Configure GPU passthrough with Ansible Playbook

### Stage 2b — Dede build
- [x] Create answer file (reuse install media from Stage 2a)
- [x] Install Proxmox

### Stage 2c - Meta build
- [x] Create Ubuntu server media
- [x] Create Ubuntu cloudinit
- [x] Install Ubuntu Server
- [x] Move meta to lab

### Stage 2d - Ansible
- [x] Create proxmox API user for semaphore
- [x] Create and test basic Ansible runbook for proxmox hosts.
- [x] Onboard meta to Semaphore.

## Milestone 3 — Proxmox Config and OPNsense

Build out full proxmox config (storage connectivity, DNS, NTP, virtual networks, templates, ISOs), and deploy first VM - OPNsense. That will allow internet connectivity from all nodes in the lab, and allow for  switching off the wifi card in waddle.

### Stage 3a — Proxmox networking & storage
- [x] Make vmbr0 VLAN-aware on both nodes
- [x] Decide and configure ISO storage (local vs rick NFS)
- [x] Configure NTP
- [x] Add dede's MX500 as an lvmthin VM pool

### Stage 3b — OPNsense (via OpenTofu)

**OpenTofu foundation**
- [x] Install OpenTofu (add to Brewfile)
- [x] Create tofu project skeleton (providers.tf, main.tf, variables.tf)
- [x] Wire bpg/proxmox provider to the API token (env var, not committed)
- [x] Gitignore tfstate, .terraform/, tfvars

**ISO**
- [x] Download OPNsense installer ISO
- [x] Upload ISO to rick-nfs

**Provision VM**
- [x] Define OPNsense VM in OpenTofu (dede; boot from ISO; net0 tag=4 WAN, net1 tag=10 LAN; local disk)
- [x] tofu apply to create the VM

**Install & configure**
- [x] Install OPNsense from ISO (console/VNC)
- [x] Configure WAN (VLAN 4) and LAN (VLAN 10) interfaces
- [ ] Configure outbound NAT for lab subnets (10.x)
- [ ] Decide how much OPNsense config is captured as code vs GUI

**Cut over**
- [ ] Point bandee default route at OPNsense LAN
- [ ] Verify lab internet from a Proxmox node
- [x] Disable waddle wifi (done in December 2026, with coo in place of OPNsense)

### Stage 3c - Proxmox post internet connectivity config
- [ ] Switch to no-subscription repos + updates
- [ ] Install sudo on Proxmox nodes

## Milestone 4 — Kubernetes foundation

Preparing for Kubernetes, use the spare XPS laptop (meta) to run as a bare metal Kubernetes control plane. Install Kubernetes control plane and CAPI elements, and get connected to the Proxmox API so as to provision VMs as worker nodes.

## Milestone 5 — Kubernetes workloads

Provision worker node pools on kirby and dede via CAPI. Aim to have a functioning multi-node cluster ready for workloads, including GPU-enabled workers on kirby. Deploy AWX.

## Items to Scheduled

- Deploy OPNSense for hide NAT out to the internet/eero network (Deploy VM with VLAN 4 and 10 attached)
- Switch DNS host management to using the Ansible API or a collection, rather than being in the Docker Compose file which requires a restart of the container every time a DNS record is added.
- Add manually configured switch config items to Ansible playbook.
- Deploy PDM

## Completed

Finished items from the current to-do, kept for reference. See docs/history.md for the detail.

### Zigbee
- [x] Deploy Mosquitto and Zigbee2MQTT on waddle, using the Sonoff Dongle Lite MG21
- [x] Pair the lab plug with the lab moved to another socket (power-on behaviour on, no low overload limits), and confirm its power readings
- [x] Pair the heater plug (power-on behaviour off)
- [x] Update both plugs' firmware (the lab plug with the lab moved to another socket)
- [x] Set and test the heater plug's inching failsafe (3599.5 seconds, mode `OFF`; see docs/zigbee.md)
- [x] Pair the Bosch Room Thermostat II (BTH-RM, via its install code) and update its firmware

### Nutanix
- [x] Restart the nova cluster
- [x] Set the name and NTP servers to 10.0.10.10 in Prism Element and Prism Central (done in the GUI)
- [x] Write nova01's shutdown and startup steps
- [x] Set up OpenTofu for Prism Central: encrypted state in a QuObjects bucket on rick, and the `tofu` service account created from `tofu/nova-bootstrap`
- [x] Manage the AHV subnets with OpenTofu: import `vlan10-mgmt`, and create `vlan20-k8s` and `vlan30-workloads` with IP pools
- [x] Import the NKP v2.19.1 node image into OpenTofu (`tofu/nova/images.tf`)

### waddle
- [x] Retire the wifi workaround (radio kept off by the playbook, wifi profile deleted)
- [x] Run Configure waddle in Semaphore, to confirm the wifi change is captured in code
- [x] Fix `sudo: unable to resolve host waddle` (the playbook now sets the `127.0.1.1` line in `/etc/hosts`)

### Network
- [x] Add bandee's gi24 (coo WAN, VLAN 4) to bandee's vars and run Configure bandee; update the network, coo and bandee docs
- [x] Change bandee's `chris` and `semaphore` passwords before they expired on 31 December 2026
- [x] Turn off password ageing on bandee (`passwords aging 0`), as the passwords are unique and kept in 1Password, and routine access uses SSH keys

### Clean-up
- [x] Remove tofu/opnsense (kept in git history)
