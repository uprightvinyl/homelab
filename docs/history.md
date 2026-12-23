# uprightlab — Build History

## December 2026

### Wednesday 23rd

- Settled how NKP will be installed: air-gapped, pulling from an external Harbor registry, to mimic a typical customer setup. Harbor will have a Let's Encrypt certificate, issued through a Cloudflare DNS challenge so nothing needs exposing to the internet, rather than one from an internal CA that would need running and trusting everywhere.
- Added the Ubuntu 24.04 server cloud image to Prism Central with OpenTofu, for general-purpose VMs. It's the first image built from a public, dated URL with a checksum, so it can be recreated from code.
- Gave meta a new purpose. It was going to be the Kubernetes control plane, which NKP on nova replaces. It will become an always-on host for Claude Code, as running it remotely from a MacBook that's often asleep was unreliable, and will be tried as the NKP bastion, although it has fewer cores than Nutanix asks for. As a laptop it runs independently of the hosts being rebuilt.
- Decided to rebuild dede as a single-node Nutanix CE cluster rather than bring it back on Proxmox, so both hypervisors are managed from the same Prism Central. Harbor will be its first job. Opened it up and confirmed the M.2 2242 slot is free, then ordered a 128GB M.2 SATA SSD for AHV boot and a 1TB 2.5" SATA SSD for data; the Samsung 980 will be the CVM disk. Corrected its CPU in the hardware inventory and added its drive slots.
- Checking bandee's config showed both of its accounts' passwords were due to expire on 31 December. Reset them and turned off password ageing, which is now in the bandee playbook.

### Tuesday 22nd

- Started managing Prism Central with OpenTofu, beginning with the AHV subnets. Planning over the previous few days settled on keeping state in a new `uprightlab-tofu` bucket on rick, using QNAP's QuObjects S3 service (versioning on, keeping 50 versions, no object lock), with OpenTofu encrypting the state itself. Changes are applied by hand from the Mac for now; Flux with the Tofu Controller can take over once NKP is running, using the same state. Secrets come from 1Password through the 1Password CLI (`op run`), now in the Brewfile. OpenBao was considered as a more cloud-native secrets store and added to the to-do list as a later addition rather than a replacement.
- The first `tofu init` showed rick's S3 endpoint working, and the first plan showed QuObjects supports OpenTofu's lock file, so no separate locking service is needed. rick's HTTPS certificate is QNAP's default and expired in March, so certificate checks are skipped for now.
- Created a `tofu` service account in Prism Central from a separate bootstrap folder that runs as admin, using a reusable module so NKP's accounts can follow the same pattern. The first apply created the account but Prism Central rejected its authorization policy, because the description contained brackets; with a comma instead, the policy was created and a second plan showed no changes. The account's API key was created by hand and stored in 1Password.
- Imported the hand-made `vlan10-mgmt` subnet, which Prism Central runs on, by generating its configuration from the live subnet and trimming it until the plan showed only the import. It's VLAN 0 in Nutanix terms, as VLAN 10 is untagged on nova01's trunk. Then created `vlan20-k8s` and `vlan30-workloads` with Nutanix-managed pools (`.100–.199`), handing out waddle for DNS. The NTP option was dropped after the next plan kept trying to add it: basic AHV IP pools don't store it.
- Brought Prism Central's images under OpenTofu. Of the two images there, only the NKP v2.19.1 node image was imported. It was added from a signed Nutanix portal link, which expired after about a day, so the code records the unsigned download path in a comment and ignores the source, keeping the signed link out of the repo. The Ubuntu 26.04 desktop ISO, added for a desktop jump box that's no longer planned, was left unmanaged until it's either deleted or imported.

### Tuesday 15th

- Moved the lab within the shed to make room for a home trainer, and re-cabled it to cut down on cables now it sits next to the powerline adapter. bandee's uplink (gi26, VLAN 4) now goes to the Eero's second port, and coo's WAN (eth0) moved from the powerline adapter to a new VLAN 4 access port on bandee, gi24, so a single cable connects the lab to the home network. gi24 was set by hand and will be added to Ansible next. coo kept its reserved address, and the lab's internet through coo was confirmed working.
- The Zigbee dongle hadn't been plugged back in after the move, so Zigbee2MQTT failed to start; it resumed its network once the dongle was reconnected. Mounting the dongle properly is now on the to-do list.
- Retired waddle's wifi workaround. With coo providing the lab's internet, waddle's wifi was only adding a second default route, which it preferred. Turned the radio off, deleted the wifi profile (which held the home wifi password), and added a playbook task to keep the radio off. Pi-hole and the Cloudflare tunnel carried on working over eth0. Pi-hole's query history showed no home devices using it, so nothing on the home network depended on waddle's wifi address.
- Corrected the startup steps: Prism Central's VM is named `NTNX-10-0-10-32-PCVM-1792152637` in AHV (`pc` is only its DNS name), and Prism Central now has its own step, as its cluster has to be started over SSH once the VM has booted.
- Brought this morning's hand changes under Ansible. Added gi24 to bandee's access ports; the Semaphore run reported no changes, confirming the code matches the switch, and showed Semaphore can still reach bandee without waddle's wifi. Fixed waddle's `/etc/hosts`, which still named the host `raspberrypi` from the OS image and made every sudo command warn that it couldn't resolve `waddle`. The waddle run changed only that line, and the wifi task confirmed the radio was already off.
- Reviewed the task list: moved finished items to a Completed section, and removed the OpenTofu OPNsense config, which coo replaced.
- Set up and tested the heater plug's inching failsafe, using a 30-second timer for the tests. The first attempt, with inching mode `ON`, did nothing when the heater was turned on; mode `OFF` is the one that turns the plug off after the timer, as the mode names the action at the end of it. Re-sending "on" doesn't restart the timer, the setting survives a power cut, and the physical button follows it too. Set the real timer to 3599.5 seconds, the maximum, so the heater never runs for more than an hour without being restarted. The setting can't be read back from the plug, so it's recorded in a new docs/zigbee.md, along with both plugs' settings. Also confirmed the lab plug kept its settings through its firmware update.
- Paired the Bosch Room Thermostat II (`garden-office-thermostat`, the battery BTH-RM). Bosch devices need their install code, from the QR code, adding in Zigbee2MQTT before they can join; after that it joined and completed its interview first time. Updated its firmware from 514 to 34171536 while it was next to the dongle, which took about 47 minutes. That turned out to be v0.2.9, which Zigbee2MQTT warns drains the batteries; the known issue had been noted before buying but wasn't checked before updating, and the new bootloader rules out rolling back, so the battery is being watched until Bosch's fix is available. It isn't linked to the heater yet, and still needs moving to the garden office and its link quality checking.

## November 2026

### Friday 27th

- Powered the lab down fully to pair the lab's smart plug safely. nova01 was shut down from its CVM, scheduling the AHV host's shutdown first and then shutting the CVM down. The lab's multi-way was moved to another socket while the plug was paired with nothing plugged into it, then moved back. bandee, coo and waddle came back by themselves when power returned; nova01 and rick stayed off until powered on.
- Paired the lab plug (`lab-plug`) and the garden office heater plug with Zigbee2MQTT. The lab plug comes back on after a power cut and has no low overload limits; the heater plug stays off after a power cut. The lab draws about 26 W with just bandee, coo and waddle, and about 126 W with nova01 (cluster stopped) and rick added.
- Documented nova01's shutdown and startup, and how to move the lab's power supply.
- Restarted the nova cluster and Prism Central, and added the Prism Central start to the startup steps. Set waddle as the only DNS and NTP server in both Prism Element and Prism Central, removing coo's old address and the external defaults. This was done in the GUI, so moving it to code (CLI, Ansible or Terraform) is now on the to-do list.

### Tuesday 24th

- Moved Pi-hole on waddle to UK time, syncing from `uk.pool.ntp.org`, and refreshed its lab host records: kirby removed, rick corrected to 192.168.4.20, and coo, nova01, nova and pc added. waddle's NTP server was already running and reachable, so it was not the cause of the time problems elsewhere.
- Fixed bandee's clock, which had been stuck in 2023. waddle was listed as a time server but without polling enabled, so bandee never queried it. The playbook now checks for polling, removes the SG350's default time servers so waddle is the only source, and sets GMT with BST summer time.
- Started planning Zigbee home automation on waddle, using a Sonoff Dongle Lite MG21 with Mosquitto, Zigbee2MQTT and Home Assistant, to monitor the lab's power and control an electric heater. Ordered a second Sonoff S60ZBTPG plug and a Bosch Room Thermostat II.
- Deployed Mosquitto and Zigbee2MQTT on waddle via Semaphore. The dongle connected first time and formed a new Zigbee network on channel 25, with no devices joined yet. Once it arrives, the new plug will be paired first and swapped in for the lab's existing one with everything powered down, rather than pairing the existing plug while it feeds the lab.

### Wednesday 18th

- Rebuilt coo as the lab's permanent edge NAT. Removed the interim bridge, DHCP pool, DNS forwarder and port forwards, moved eth1 to 10.0.10.2 on bandee gi25, and pointed bandee's default route at coo. The lab now has outbound internet without relying on waddle's wifi workaround. Remote access is via the Cloudflare Tunnel and WARP, with a jump box planned as a break-glass.
- Brought coo under Ansible. After testing both against coo, `community.network.edgeos_config` was chosen over `vyos.vyos` — the VyOS modules hang on the EdgeOS pager — and pinned at 5.1.0, its final release. The new coo playbook manages the lab route, outbound NAT, NTP, time zone, domain and hardware offload; the first run committed and saved cleanly, a second run made no changes, and the Configure coo template now runs the same way from Semaphore.

### Tuesday 3rd

- Tidied bandee's switch ports now the lab is reassembled: nova01 settled on the gi3 trunk (native VLAN 10); gi4 cleared and shut down, freed from the retired kirby and reserved for dede's eventual return; and gi25 added as a VLAN 10 access port for coo's LAN side. Applied the change via Semaphore and verified each port on the switch.
- Connected coo's WAN (eth0) to the spare powerline port on the Eero segment, with a reserved static lease (192.168.4.253), and confirmed it is reachable — the first step of rebuilding coo as the lab's permanent edge NAT. The LAN side (eth1 → gi25) and the NAT/routing cutover follow next.
- Retired kirby from the lab, to be repurposed as a sim-racing PC (it keeps its Quadro P4000; the Crucial P1 NVMe may later be reclaimed for dede). Moved its entry to a new Retired section in the hardware inventory.

## October 2026

### 27th October – 2nd November

- Brought the lab's home network back up after the Australia → UK move: set up the newly-arrived Eero mesh and switched the Virgin Hub into modem mode, so the Eero is the sole router and a layer of NAT is removed.
- Reconnected and powered up the lab hardware — bandee, waddle, rick and nova01 are plugged in and running. Verified connectivity: SSH to bandee, HTTPS to rick, and from bandee reached nova01 and waddle by ping.

### Thursday 15th

- Lab hardware arrived from the Australia→UK move. Reshuffled disks to resolve the Nutanix CVM failing to start — the Crucial P1 NVMe (Silicon Motion SM2263) can't be VFIO-passed to a CVM, so it moved to kirby for Proxmox use. nova01 was given a Samsung 970 EVO Plus 1TB (CVM/hot tier) and dede's 1TB MX500 (data), with the Intel S3510 as boot; dede's VM pool moved onto the 256GB Micron (renamed `mx500` → `vmdata`).
- Reinstalled Nutanix CE successfully and created the single-node `nova` cluster; Prism Element is up on VIP 10.0.10.30. Set up remote access to Prism and the CVM via port-forwards on coo, changed all default Nutanix passwords (stored in 1Password), and brought the lab docs into line with the final build.

### Tuesday 6th

- Built nova01, the first node of the nova cluster — an HP Z4 G4 running Nutanix Community Edition (AOS 6.8.1 / AHV). Installed on the management range behind coo (host 10.0.10.20, CVM 10.0.10.21); booted successfully, with the gateway and internet reachable. Reserved the 10.0.10.20–39 block for the Nutanix cluster (node host/CVM pairs, Prism Element VIP, Prism Central and the data services IP).

## September 2026

### Tuesday 22nd

- Built coo, a Ubiquiti EdgeRouter ERLite-3, as the lab's edge router, ahead of the rest of the lab arriving from shipping. In this interim standalone setup it provides internet access (NAT), DHCP and DNS on the management range for the new Nutanix host (Z4), which can therefore be built now with its final IP. coo will become the lab's permanent edge NAT, replacing the planned OPNsense VM and the waddle wifi workaround.

## July 2026

### Monday 13th July

- Opentofu bootstratped and OPNsense VM deployed.
- OPNsense installed and interfaces configured.
- Lab cleanly shutdown for tranist.

### Sunday 5th

- Configured second disk on dede

### Saturday 4th

- Added NFS storage from rick to the two proxmox hosts
- Added static route on rick so it can route to the 10.x.x.x networks
- Configured NTP on waddle and configured all other hosts to use waddle for their time source (including bandee)

### Friday 3rd

- Added VLAN aware networking to proxmox hosts
- Moved proxmox network config to a task in sempahore

## June 2026

### Monday 15th

- Onboarded meta to ansible and semaphore.
- Hardened config on meta to avoid sleep.
- Switch proxmox nodes to be VLAN-aware. Management IP stays untagged on native VLAN 10.

### Sunday 14th

- Added chris user to proxmox hosts.
- Onboarded proxmox hosts to semaphore.

### Saturday 13th

- Replaced GPU in kirby with a secondhand RTX 3060 12GB.

### Friday 12th

- meta built, connected and SSH access confirmed

## May 2026

### Wednesday 27th

- Updated semaphore to run from a custom image build that supports RSA keys to connect to bandee
- Added remaining switch config.
- Milestone 1 now completed!

### Tuesday 26th

- Moved to using Claude Code, still in advisory mode.
- Scanned repository with gitleaks and updated files such as README.md and LICENSE.
- Made repository public.
- Built out components for bandee's build, with a loop built to make the playbook idempotent as bandee has limited facts support.
- Added bandee's playbook to Semaphore and tiggered first automated gitops loop by adding an additional VLAN to the existing playbook.

### Saturday 23rd

- Setup remote access using Cloudflare WARP. 
- Completed initial Semaphore setup, getting the config of waddle to apply via Semaphore from GitHub, rather than manually from my Macbook. Setup auth so that Semaphore uses its own user, rather my user, to make it clear who/what is performing each action.

### Friday 22nd

- First time working with Ansible. Docker Compose file written for waddle to deploy Pi-hole, Cloudflared and Semaphore. Folder structure and playbook written to get Docker and Docker Compose running. Successfully got Pi-Hole and Semaphore available on the network, and Cloudflare Tunnel into a healthy status.
- Had to enable wifi on waddle to allow it to get internet access. The Eero network has no support for static routes and so has no idea where to route return packets for anything other than its own 192.168.4.0/22 network. Will likely fix this later by deploying OPNsense for outbound NAT.

### Thursday 21st

- Picked up a few supplies from Scorptec, including a case and power supply for the Pi 5, and 2 x SD card (one spare, one for the DakBoard Pi 3 so the one it was using could go into the Pi 5).
- Built the cloud-init config for waddle and then flashed the SD card with the image including the config files.
- After some trial and error, mainly due to typos, successfully booted waddle on to the network.

### Wednesday 20th

- Reset and reconfigured bandee to uplink via the Eero, rather than the Telstra modem. This means that if the modem is changed or no longer required, the homelab is insulated from that change. A lot of trial and error was required for this, but I managed to get a clear and repeatable process documented at [network/bandee/setup.md](network/bandee/setup.md). The management IP was placed on the 192.168.4.0/22 Eero range rather than the planned 10.0.10.x management VLAN, as the Eero has no knowledge of the 10.x.x.x ranges. See docs/decisions.md for full reasoning.
- Switched out the Raspberry Pi 5 in my DakBoard for a spare Raspberry Pi 3. The DakBoard doesn't need all the power of the 5, but the homelab does :D. 

### Monday 18th

Kirby is being built first. It is "new" hardware so sits under my desk whilst being built. Once Proxmox is installed, it will be moved to the homelab under the stairs. Dede will be rebuilt in place as it is already under the stairs. Kirby will need the service key adding after being built as it will be built before the Raspberry Pi node (waddle). Dede will be built once the waddle node is running and the Ansible playbook and Proxmox `answer.toml` are finalised during the build of kirby. At that point dede will not need the service key added, it will already be included in the `answer.toml`.
