# uprightlab - waddle Setup

## Image Setup

0. Ensure [workstation/setup.md](../../workstation/setup.md) has been completed.

1. Head to [https://www.raspberrypi.com/software/operating-systems/](https://www.raspberrypi.com/software/operating-systems/) and grab the URL for the latest Raspberry Pi OS Lite release. It needs to be based on Debian Trixie to include cloudinit support.

1. Run `diskutil list` to confirm the path for the destination device to write to with the `rpi-imager`

1. Run the following command from the `homelab` folder to prepare the OS install image for waddle

    ```
    rpi-imager --cli \
    --cloudinit-userdata cloud-init/waddle/user-data \
    --cloudinit-networkconfig cloud-init/waddle/network-config \
    *downloadurl* \
    *device*
    ```

    For example:

    ```
    rpi-imager --cli \
    --cloudinit-userdata cloud-init/waddle/user-data \
    --cloudinit-networkconfig cloud-init/waddle/network-config \
    https://downloads.raspberrypi.com/raspios_lite_arm64/images/raspios_lite_arm64-2026-04-21/2026-04-21-raspios-trixie-arm64-lite.img.xz \
    /dev/disk4
    ```




## Internet Access

waddle gets its internet access over eth0, via bandee and coo (the lab's edge NAT), so coo must be set up first; see [bootstrap/coo/setup.md](../coo/setup.md). Wifi is not used: the waddle playbook keeps the radio off, and waddle has no wifi profile.

Before coo existed, waddle used a temporary wifi connection to the Eero for internet access, as the Eero has no return route to the lab. This was retired in December 2026. With WARP disconnected, reach waddle from the home network through coo: `ssh -J chris@192.168.4.253 chris@10.0.10.10`.