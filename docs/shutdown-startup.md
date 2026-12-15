# uprightlab — Shutdown & Startup Procedure

Steps to fully power the lab down and bring it back up — e.g. for relocation or extended downtime. Order matters: shut down consumers before providers; start providers before consumers.

## Shutdown

1. **Capture state first** — commit and push everything; confirm `git status` is clean.
2. **Shut down meta** — `sudo shutdown -h now`.
3. **Shut down the Proxmox nodes** (dede, when re-added) — UI *Shutdown* or `sudo shutdown -h now`. Before rick, so the `rick-nfs` mount unmounts cleanly.
4. **Shut down Prism Central** — before nova01 and waddle, as remote access relies on WARP via cloudflared on waddle. SSH to the Prism Central VM (`ssh admin@10.0.10.32`), run `cluster stop` and type `I agree` if prompted. Once `cluster status` shows its services are down, shut the VM down from inside: `sudo shutdown -h now`.
5. **Shut down nova01** — before waddle, for the same reason.
   1. Wait for the VMs to shut down: SSH to the CVM (`ssh nutanix@10.0.10.21`) and run `acli vm.list power_state=on`. `cluster stop` fails while any VM is running, and Prism Central's VM takes a few minutes to shut down after step 4. Repeat until the list is empty.
   2. Stop the cluster: run `cluster stop` on the CVM and type `I agree` when prompted, then check with `cluster status`.
   3. Schedule the AHV host's shutdown from the CVM:

      ```
      ssh root@192.168.5.1 "shutdown -h +5"
      ```

      Check the command succeeded and the host reports a shutdown scheduled in five minutes before going on. `192.168.5.1` is the host's internal address, which the CVM can always reach. To cancel the host's shutdown, run `ssh root@192.168.5.1 "shutdown -c"` from the CVM.
   4. Shut down the CVM straight away:

      ```
      cvm_shutdown -P now
      ```

      The CVM takes a minute or two to shut down, and the host powers off at its scheduled time. Once the CVM is down, the host's shutdown can no longer be cancelled from it.
6. **Shut down waddle** — `sudo shutdown -h now` (stops Pi-hole / Semaphore / cloudflared cleanly; data persists on volumes).
7. **Shut down rick** — QNAP UI *Shutdown* (parks the HDDs for transit). Disconnect Cloudflare WARP first, as rick is on the home network, then log in at `https://192.168.4.20/`.
8. **Power off bandee** — SSH in (`ssh chris@192.168.4.254`), `copy running-config startup-config`, then pull power. (No graceful shutdown; saved config is enough.)
9. **Power off coo** — its config is saved by the coo playbook, so it can be powered off last.

## Startup

0. **Eero** — power on and confirm it has internet (needed for coo's WAN, NTP upstream, and the Cloudflare tunnel).
1. **bandee and coo** — power on first (network fabric and the lab's internet). Both boot from their saved config; no action needed.
2. **rick** — power on (storage available before the nodes mount it).
3. **waddle** — power on. Confirm it has internet; provides DNS, DHCP, NTP, Semaphore. Check `docker ps` shows `zigbee2mqtt` running: if the Zigbee dongle wasn't plugged in at boot, the container stays `Exited` and won't retry. Plug the dongle in, check it appears in `ls /dev/serial/by-id/`, then run `docker start zigbee2mqtt`.
4. **Proxmox nodes** (dede, when re-added) — power on; they mount `rick-nfs`.
5. **meta** — power on.
6. **nova01** — power on; the CVM starts on its own. After a few minutes, SSH to the CVM (`ssh nutanix@10.0.10.21`) and run `cluster start`. Once `cluster status` shows all services as `UP`, start Prism Central's VM. Its AHV name is `NTNX-10-0-10-32-PCVM-1792152637` (`pc` is only its DNS name); confirm with `acli vm.list` if unsure:

   ```
   acli vm.on NTNX-10-0-10-32-PCVM-1792152637
   ```

   Or in one step from the workstation (with WARP connected): `ssh nutanix@10.0.10.21 'source /etc/profile; acli vm.on NTNX-10-0-10-32-PCVM-1792152637'`.
7. **Prism Central** — its cluster was stopped at shutdown, so it has to be started by hand once the VM has booted. After a few minutes, SSH to the Prism Central VM (`ssh admin@10.0.10.32`) and run:

   ```
   cluster start
   ```

   Check with `cluster status` that its services are `UP`. Prism Central then takes 10–20 minutes to come up at `https://10.0.10.32:9440`.

## Moving the lab's power supply

The lab's multi-way adapter is fed through the `lab-plug` Zigbee smart plug, which monitors the lab's power use. Anything that cuts the plug's power — moving the lab to another socket, or a firmware update on the plug — takes waddle down with it, including Zigbee2MQTT. So treat it as a planned power cut:

1. Follow the shutdown order above (steps 1–5 and 7), but leave waddle, bandee and coo running for now.
2. Shut down waddle, then save bandee's and coo's config:
   - waddle: `ssh chris@10.0.10.10 'sudo shutdown -h now'`, then wait for its activity light to stop.
   - bandee: `ssh chris@192.168.4.254`, then `copy running-config startup-config`.
   - coo: `ssh chris@192.168.4.253`, then `configure`, `compare saved`, `save`, `exit`. If `exit` complains about uncommitted changes, investigate before saving.
3. Switch off and move the multi-way. Powering it again brings up bandee, coo and waddle by themselves; nova01 and rick stay off until powered on.
4. With the lab plug free, do whatever needed it free, such as pairing or a firmware update. Its Zigbee2MQTT page is reachable at `http://10.0.10.10:8080` with WARP connected.
5. To move the lab back onto the plug, repeat steps 2–3. With power-on behaviour set to `on`, the plug switches on as soon as it is plugged in.
6. Power on rick, then nova01, and run the post-startup checks.

Notes:
- **WARP and the home network:** with WARP connected, SSH to devices on the home network (bandee, coo, rick) fails. Disconnect WARP for those, and reconnect it for VLAN 10 addresses. With WARP disconnected, VLAN 10 hosts can still be reached through coo, e.g. `ssh -J chris@192.168.4.253 chris@10.0.10.10`.
- **Lab plug firmware:** only update it with the lab on another socket, as the update may restart the plug.
- **Lab plug settings:** power-on behaviour `on`, no inching, and no minimum-power or minimum-current overload limits, so the plug never switches the lab off by itself.
- **Typical draw:** about 26 W for bandee, coo and waddle alone, and about 126 W with nova01 (cluster stopped) and rick added.

## Post-startup checks

- DNS resolves (`ping waddle.lab.uprightlab.com` via Pi-hole).
- Nodes reachable on VLAN 10; `rick-nfs` shows `active` in `pvesm status`.
- NTP synced (`chronyc sources` on nodes / `timedatectl` on meta point at waddle).
- Lab internet via coo: `ping 1.1.1.1` from bandee succeeds.
- waddle has internet; Cloudflare tunnel healthy in the dashboard (WARP access restored).