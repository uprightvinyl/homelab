# uprightlab — Design Decisions

## Philosophy

### Use of AI

The homelab is primarily a learning environment. AI guidance is used to help understand concepts, accelerate implementation and for troubleshooting. However, AI is not blindly followed, as this defeats the primary learning purposes of this lab environment.

Whilst AI tools are used to assist in building and operating this lab, they are primarily used in an advisor capacity. Changes are not made without full understanding of their impact, and most code is written by humans. AI generated code is only generated for mundane tasks that are repeating a pattern already established by human work.

## Infrastructure

### bandee management interface

- Bandee's management interface lives on the Eero network, so I can access it whilst on the wifi. Bandee's management interface would be unreachable if configured on one of the other lab networks, as the Eero has no knowledge of those and so routes everything outside of its network to the internet.

### meta as dedicated bare metal Kubernetes control plane

- The Dell XPS 13 9350 runs the Kubernetes control plane on bare metal,
  outside of Proxmox, keeping it independent of the hypervisor layer
- Its built-in battery provides UPS-like resilience during power
  outages, keeping the control plane available while other nodes
  lose power

### Docker Compose used for services on waddle

- waddle will run lightweight infrastructure services, such as Pi-hole. These will run as Docker containers, allowing the container focus of the environment to be maintained, even on this small node that is not part of a k8s cluster.
- The configuration for Docker containers running on waddle will use Docker Compose, and the Compose files will be stored in GitHub.

### Ansible Gitops Workflow using Semaphore running on waddle

- waddle running on a Raspberry Pi 5 provides sufficient resources to run Semaphore alongside DNS and DHCP services.
- Semaphore will be deployed using Docker Compose, and then will be used to configure all other nodes in the lab via Ansible playbooks stored in GitHub.
- The initial bootstrap configuration of waddle will be carried out using an Ansible playbook run from the Macbook workstation.
- waddle will use SQLite for the Semaphore database, its embedded so keeps things simple by avoiding another container for MYSQL or PostgreSQL.

### VLAN-aware bridge on the Proxmox nodes

Each node's `vmbr0` bridge is made VLAN-aware. The uplink `lan0` sits on a switch trunk carrying VLANs 4, 10, 20 and 30, so a VLAN-aware bridge lets each VM's NIC be tagged onto the VLAN it belongs to — for example OPNsense with a WAN leg on VLAN 4 and a LAN leg on VLAN 10, and future Kubernetes workers on VLAN 20.

The node's own management IP stays on `vmbr0` directly, untagged. Because the trunk's native VLAN is 10 — the management VLAN — untagged frames from the host are treated as VLAN 10 by the switch in both directions, so management connectivity is preserved when the bridge becomes VLAN-aware. The IP is deliberately not moved to a tagged VLAN sub-interface: that would send tagged frames where the switch expects untagged native traffic and would break access. This only holds because the management subnet aligns with the trunk's native VLAN; if management were on a tagged-only VLAN, a tagged sub-interface would be required instead.

### DNS

- waddle will host an authoritative DNS server for the lab.
- upstream DNS will be provided using Cloudflare (1.1.1.1), initially this will not use a tunnel for DNS-over-HTTPS from waddle. This is for simplicity as there is no real need to encrypt DNS requests at this stage. This decision may be reviewed in the future, more out of curiosity than necessity.

### Checking switch state with show commands, not gathered facts

The bandee playbook needs to know the switch's current state — which VLANs exist, how ports are configured etc, so that a change is it only applied when something has actually drifted. The playbook does this by running targeted `show` commands with `community.ciscosmb.command` (e.g. `show vlan`) and guarding each change with a `when:` condition, rather than gathering structured facts with `community.ciscosmb.facts`.

The facts module, `community.ciscosmb.facts`, is the obvious first choice, but it doesn't expose the data needed effectively. Its facts are limited to model, version, hardware, interfaces, neighbours and the raw running-config — there is no list of configured VLANs. The two facts that look relevant aren't: `ansible_net_config` is just the running-config as text (so the text still needs parsing, only its a larger blob - show vlan vs the full running config), and `ansible_net_interfaces` lists the Layer 3 VLAN *interfaces* (SVIs), not Layer 2 VLAN-database membership — a VLAN can exist without an SVI, so it would give the wrong answer.

`show vlan` is therefore the most direct and authoritative source for "does this VLAN exist", and the lightest: the facts module runs a batch of show commands across every subset, whereas the guard needs just one. The general preference remains structured facts over text parsing wherever a collection provides them — this collection simply doesn't, so a targeted `show` is the pragmatic choice.

### Pinning Semaphore's encryption key

Semaphore encrypts its Key Store (SSH keys, the Ansible Vault password, the Cloudflare token) with a single AES-256 key, `SEMAPHORE_ACCESS_KEY_ENCRYPTION`. If it isn't set explicitly, Semaphore generates one and stores it inside the container filesystem — outside the data volume — so it is lost whenever the container is recreated, leaving the persisted database undecryptable ("cannot decrypt access key"). Because the Semaphore image is now a custom build that is rebuilt and recreated on deploy, the key is set explicitly: generated with `openssl rand -base64 32`, stored in 1Password, and injected via the gitignored `secrets-external.yaml` vault → `.env` → Compose. It is kept out of the committed vault because, combined with the database, it would expose every stored credential — including the Ansible Vault password.

### Proxmox nodes managed via API; OS-level automation intentionally minimal

Proxmox exposes a full REST API for everything hypervisor-specific: VM provisioning, storage, networking, cluster management and user administration. Rather than managing these through OS-level Ansible tasks over SSH, the `community.proxmox` collection is used to interact with the API directly. This is both safer (Proxmox owns its own config files, particularly `/etc/network/interfaces`) and more idiomatic — the same path used by Terraform, Cluster API and other ecosystem tooling.

SSH-based Ansible automation on the Proxmox nodes is therefore intentionally minimal, limited to one-off OS-level changes that the API cannot make. The only task in this category is enabling Intel IOMMU and loading VFIO modules on kirby for GPU passthrough (`ansible/playbooks/proxmox-os.yaml`), which is run once from the workstation and never needs to run again.

The root user is left enabled on both nodes as the SSH bootstrap entry point. A 'chris' user is added to proxmox hosts for SSH access that is consistent with all other hosts. However,  day-to-day access and all ongoing automation use a Proxmox API token.

### Standalone Proxmox nodes, not a cluster

kirby and dede are kept as standalone Proxmox nodes rather than joined into a cluster. The decision follows from storage: the NAS (rick) isn't performant enough to serve as primary VM storage, so VMs use node-local storage on each host. With local rather than shared storage, the two headline benefits of a Proxmox cluster — high-availability failover and seamless live migration — aren't available anyway, since both depend on shared storage. Clustering would therefore buy only management convenience, not resilience.

It would also actively reduce robustness. A two-node cluster has no quorum majority, so if one node goes down the survivor loses quorum and drops to read-only — it can't start or stop VMs until the other returns. Two independent standalone nodes have no such failure mode; each is self-sufficient. Restoring quorum would mean adding a QDevice (a third corosync vote, typically hosted on waddle), which adds a component purely to claw back robustness that clustering gave away — a poor trade for management tidiness alone, and one that breaks the principle of keeping the Proxmox nodes' OS footprint minimal.

Standalone nodes also suit the eventual Kubernetes design. Worker VMs provisioned via Cluster API are treated as cattle: they don't migrate, and if a node fails the cluster reprovisions elsewhere. That failure-handling already lives at the Kubernetes layer, so cluster-level HA underneath it would be redundant.

### Unified management via Proxmox Datacenter Manager

The one genuine benefit clustering offered — a single console across both nodes — is provided instead by Proxmox Datacenter Manager (PDM), which is purpose-built to manage multiple standalone nodes (and clusters) from one pane without joining them. This gives a unified inventory, guest and snapshot view across kirby and dede while each node stays fully independent, resolving the management-convenience question without reintroducing the quorum fragility above. PDM is used for human, console-based management; automation continues to talk to each node's API directly via Ansible and the community.proxmox collection. PDM runs as its own lightweight appliance (VM or LXC) alongside the nodes.

### Routed access to the NAS, not a dedicated storage NIC

The Proxmox nodes and the NAS (rick) sit on different VLANs — the nodes on management VLAN 10, rick on the home VLAN 4 (192.168.4.20), where it also serves home devices. To give the nodes access to rick's NFS shares (ISOs, templates, backups), rick is reached by routing rather than by giving it a second interface on a lab VLAN.

A dedicated second NIC on rick (VLAN 10) was tried first, as it keeps storage traffic on a lab VLAN and off the home network. However, the QNAP would not reliably persist a static IP on its second interface — it applied, then reverted to an APIPA address — so the approach was abandoned. Instead, rick stays single-homed on VLAN 4, with a static route (10.0.0.0/16 via bandee at 192.168.4.254) so its replies reach the lab VLANs; the nodes reach rick via bandee's inter-VLAN routing, and rick replies via the static route.

This is a clean trade for shared, non-performance-critical content. bandee (an SG350) routes between VLANs in hardware at line rate, so the extra hop costs no meaningful throughput for ISO/backup traffic, and VM disks stay on node-local storage anyway. Compute stays off the Eero network — only rick's single NIC and bandee's management remain there — so the original separation goal is preserved without the second NIC.

### Internal NTP source on waddle

When this was set up, the lab had no outbound internet, so the hosts could not reach public NTP pools directly. waddle was the exception — it had internet via its temporary wifi connection — so it became the lab's internal time source: it syncs accurate time from a public pool and serves it inward to the other hosts. coo now provides the lab's internet, but waddle remains the single time source.

This uses Pi-hole's built-in NTP server (Pi-hole v6 / FTL includes one), so no extra service is needed — waddle's single Pi-hole container already provides DNS, DHCP and NTP. The Proxmox nodes (chrony), meta (systemd-timesyncd) and bandee (SNTP) all point at waddle. This kept time working before the lab had internet, and remains good practice now that it does: a single authoritative internal source means every host agrees on time even if the internet drops, which matters for TLS certificates, cluster tokens and correlating logs.

### dede's second disk as a local VM storage pool

dede runs Proxmox and its default local-lvm on a 250 GB Samsung 980 NVMe, with a second SSD initialised as its own LVM thin pool (the `vmdata` storage) for VM disks and container volumes, so VM storage is kept separate from the OS disk.

Originally this second disk was dede's 1 TB Crucial MX500. When the Nutanix node (nova01) needed a second ≥200 GB disk the CVM could use, the MX500 was moved there (see the NVMe passthrough decision below) and dede's second disk became the 256 GB Micron 1300 — a smaller pool, to be grown later if dede needs it. The pool was renamed `mx500` → `vmdata` at the same time so the name no longer ties to a specific disk.

This is consistent with the node-local-storage decision (VM disks on local storage, not the NAS). The disk initialisation is a one-off hardware-provisioning step documented in bootstrap/dede/setup.md rather than an idempotent playbook, since it runs once and can't be cleanly re-applied.

### coo (EdgeRouter) as the lab's edge NAT

Internet access and outbound NAT for the lab are provided by coo, a Ubiquiti EdgeRouter ERLite-3, rather than by the previously planned OPNsense VM (and the interim waddle wifi workaround). A dedicated hardware router at the edge is always on and independent of any hypervisor, which removes a bootstrap dependency: the device that gives the lab internet no longer needs a Proxmox or Nutanix host to be running first. This is what lets the new Nutanix host be built — with internet access and its final management IP — before the rest of the lab returns.

coo owns only the edge role: WAN, outbound NAT and, later, firewalling to the outside. bandee keeps inter-VLAN (east-west) routing, which it does in hardware at line rate; making the EdgeRouter the sole gateway would hairpin all inter-VLAN traffic through its single trunk link (router-on-a-stick). The end state is therefore a router at the edge (coo) and an L3 switch in the core (bandee), with bandee default-routing out to coo.

The gateway address 10.0.10.1 was kept constant across the relocation. While the lab was in transit, coo held 10.0.10.1 as the standalone gateway; when the lab returned, bandee reclaimed 10.0.10.1 as its VLAN 10 SVI and coo was rebuilt as edge-only on 10.0.10.2. The Nutanix host, built during the move, kept its gateway unchanged — only its DNS moved from coo to waddle.

### Home internet: Virgin in modem mode, Eero as the router

When the lab and the Eero returned, the upstream Virgin Hub 5 was put into modem mode (a transparent bridge) with the Eero running as the primary router on 192.168.4.0/22. This keeps all of the Eero's functionality — bridging the Eero to an access point would lose it — while removing the Virgin's redundant NAT layer, so home devices are single-NATed and the lab (behind coo) is double-NATed rather than triple. coo's WAN faces the Eero network. Because the lab NATs behind coo as a single 192.168.4.x host, the Eero never needs static routes to the 10.x lab subnets — which is what allows the original waddle wifi workaround to be retired.

### Nutanix CVM disks must be passthrough-friendly (NVMe gotcha)

A Nutanix node gives its CVM direct access to the storage disks by PCI passthrough (VFIO); only the AHV hypervisor boot disk is used by the host directly. The disk originally intended as nova01's CVM/hot tier — a Crucial P1 500 GB NVMe (Silicon Motion SM2263 controller) — could not be passed through: QEMU fails with "MSI-X table & pba overlap" and the CVM will not start. This is a known defect in that controller's MSI-X layout (kernel bug 202055), not something configurable in CE — the `x-msix-relocation` workaround lives in the auto-generated CVM libvirt XML and does not persist.

The consequence for disk selection: on a Nutanix node, the CVM and data disks must each be ≥200 GB **and** passthrough-friendly — a Samsung/WD-controller NVMe, or a SATA SSD (which the CVM gets as a plain virtio disk, no passthrough). An NVMe that can't pass through can only serve as AHV boot. nova01's final layout is therefore Samsung 970 EVO Plus 1 TB (CVM), Intel DC S3510 120 GB (boot) and Crucial MX500 1 TB (data). The P1 was relocated to kirby, where Proxmox uses it directly (no passthrough) and it works fine — Proxmox is immune to this class of problem because it never passes disk controllers through to VMs for its own storage.

### Prism Central managed with OpenTofu, state on rick

Prism Central's configuration (starting with subnets, then VMs) is managed with OpenTofu and the `nutanix/nutanix` provider, using its v4 API resources. Ansible stays responsible for configuring inside the VMs.

State is kept in an S3 bucket (`uprightlab-tofu`) on rick, served by QNAP's QuObjects, rather than on the Mac — the earlier OPNsense project lost its local state and its VM had to be cleaned up by hand. The bucket keeps 50 previous versions of each state file, OpenTofu encrypts the state and plan files itself before they leave the Mac (a passphrase held in 1Password), and OpenTofu's S3 lock file prevents two runs overlapping. QuObjects still uses QNAP's expired self-signed certificate, so the backend skips certificate checks for now; lab-wide certificates are on the to-do list.

The code is split into two folders with separate state. `tofu/nova-bootstrap` runs as Prism Central's admin and manages only the `tofu` service account and its authorization policy; `tofu/nova` runs as that service account, using an API key, and manages everything else. Code shouldn't manage the identity it runs as: a bad change could remove its own access mid-run, and destroying the main folder must not delete its own account. The service account comes from a reusable module (`tofu/modules/prism-service-account`), so NKP's accounts can be added the same way. The API key is created by hand in Prism Central and stored in 1Password, so it never appears in state.

Changes are applied by hand from the Mac for now. Once NKP is running, the plan is to apply through Flux with the Tofu Controller, which can use the same folders and the same state on rick. The foundation layer (the subnets, and the cluster's own VMs) should stay outside the cluster it supports.

## Security

The general rule of storing encrypted creds in GitHub has come down to whether they could be used to access my homelab remotely, and therefore possibly my home network as well. If its just a cred that is used only for something within the lab, such as a local password, then I'm comfortable storing it encrypted in GitHub. If it is something that can be used externally, it stays out of GitHub, is injected when needed, and is stored in 1Password.

### Storing of hashed creds and public keys in GitHub

The proxmox `answer.toml` has a hashed password included. This has been included for simplicity, rather than injecting the password later or excluding the file entirely. Proxmox doesn't support passwordless config, the install will fail without a password. The password is of significant complexity that it is not simple to hack, and is unique to each host, limiting the blast radius. And this is just for a homelab, which is not a critical environment.

The file also includes public keys. These are again included for simplicity, avoiding an extra step to add these or injecting them as part of the build process. The public key is designed to be public, it is useless without the private key. Again, in a more secure or production environment, omitting these keys would be preferred, but this is for my homelab. 

Both decisions weigh simplicity over complete security, without introducing a significant security risk.

Its also worth noting that both these secrets are useless without local access to the lab.

### Use of Ansible Vault

Instead of keeping credentials in plaintext (for example in a Docker Compose `.env` file), Ansible Vault is used to encrypt variables for use with Ansible and Compose.

Vault files are split by how the credential could be used, following the security rule above:

- **`secrets.yaml` — committed (encrypted).** Holds only *in-lab* credentials that are useless without local access to the lab (for example the Pi-hole and Semaphore admin passwords). They are stored AES-256 encrypted in the repo. This is acceptable because they cannot be used to reach the lab or home network from outside, and the vault passphrase is long, high-entropy and held only in 1Password. No private keys or externally-usable secrets are placed in this file.
- **`secrets-external.yaml` — excluded from the repo.** Holds anything that could be used from *outside* the lab (for example the Cloudflare Tunnel token). It is git-ignored, stored in 1Password, and injected at run time (locally, or via Semaphore's environment).

### 1Password as the root of trust, OpenBao later for machine secrets

1Password holds every credential a person uses, and is the root of trust for everything else: the Ansible Vault passphrase, externally-usable secrets, and later OpenBao's unseal keys and root token. Tools on the Mac read from it at run time with the 1Password CLI (`op run`), which injects secrets as environment variables for a single command, so they are never written to disk; files such as OpenTofu's `.env.op` hold only `op://` references and can be committed.

OpenBao (the open-source fork of HashiCorp Vault) was considered as a more cloud-native replacement, and is planned as an addition rather than a replacement. It would provide secrets to automation (External Secrets Operator for Flux once NKP is running), a lab certificate authority through its PKI engine, and OpenTofu state encryption through its Transit engine. It is deferred because it needs an always-on host that is up before everything else (waddle, whose SD card isn't backed up yet), it starts sealed after every restart unless auto-unseal is set up, and it still needs 1Password to hold its unseal keys. Nothing built now depends on 1Password specifically: OpenTofu's providers read environment variables, so only the way those are supplied changes.

### Personal and Service Keys

A key is used for my personal Mac to access the environment. A separate "service" key is used on waddle for secure authentication between infrastructure nodes. If my machine is compromised or the key lost, avoiding reuse of that key for the services in my lab means the key only needs to be replaced on my personal device. 

### Use of RSA keys for bandee

As bandee doesn't support ED25519, RSA keys are used instead. This has to be generated separately. 

### Security Related Convenience Tradeoffs Accepted for the Lab

A few settings consciously favour convenience over hardening, because this is a non-critical learning environment on a trusted local network with no internet-facing services:

- **`host_key_checking = False`** (`ansible/ansible.cfg`) — Ansible does not verify SSH host keys. This avoids failures when hosts are rebuilt and their keys change, at the cost of host-key verification on the lab LAN. It would be re-enabled in a production or untrusted environment.
- **Passwordless sudo (`NOPASSWD:ALL`)** for the `chris` and `semaphore` users
  — lets cloud-init and Semaphore automate configuration without interactive prompts. The blast radius is limited to the lab, and access still requires the relevant SSH private key.

## OS Choice

### Meta - Ubuntu Server 24.04 LTS

- Meta will run Ubuntu Server 24.04 LTS. This aligns with what NKP uses and makes initial setup easier than dealing with Talos. A future switch to Talos may be considered, but not at this initial phase of the lab rebuild.