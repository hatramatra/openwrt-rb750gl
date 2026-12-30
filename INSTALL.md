# RB750GL installation and recovery

## Get the right files

Download the assets from the [25.12.7-r1 prerelease](https://github.com/hatramatra/openwrt-rb750gl/releases/tag/25.12.7-r1). The automatic GitHub source archives are for developers.

| File | Purpose |
| --- | --- |
| `rb750gl-25.12.7-r1-initramfs-kernel.bin` | RouterBOOT BOOTP/TFTP RAM boot only |
| `rb750gl-25.12.7-r1-sysupgrade.bin` | NAND installation from RAM or native upgrade |
| `check-nand.sh` | Read-only check on this port |
| `rb750gl-25.12.7-r1-kmods.tar.gz` | Optional offline kernel and WireGuard feed |
| `SHA256SUMS`, `SHA256SUMS.asc` | File integrity and release signature |

Download the [release verification key](release-key.asc). Check the fingerprint independently before trusting it. The project key fingerprint is `AC69 80E9 3381 5AFE E84C 2BDE 1627 BB21 D4B4 080E`. On Linux in a fresh download directory, run the following and require a good signature and an OK for every file you use.

```sh
gpg --show-keys --with-fingerprint release-key.asc
gpg --dearmor < release-key.asc > release-key.gpg
gpgv --keyring "$PWD/release-key.gpg" SHA256SUMS.asc SHA256SUMS
sha256sum --ignore-missing -c SHA256SUMS
```

## Before any write

Verify the physical RB750GL label and the [supported hardware](README.md). Back up your router and download the backup to a separate machine. Keep any credentials private. A configuration archive alone cannot restore NAND or RouterOS. Keep the original rescue images, stable power, serial console and a tested RouterBOOT Ethernet boot method. If you have no recovery plan, limit testing to RAM.

### First install, including OpenWrt 19.07.10

Do **not** run this upgrade on 19.07 itself, even with settings disabled. Its NAND writer expects a different format with spare data. The RAM installer supplies the new YAFFS writer. Never pass the RAM image to sysupgrade.

1. Disconnect upstream and other clients. On an isolated workstation Ethernet interface set 192.168.1.254/24. Connect ether1 and start serial logging at 115200 8N1. In the verified download directory prepare two separate serving roots. Substitute your actual interface name.

   ```sh
   ETH=enxYOURINTERFACE
   mkdir -p tftp http
   cp rb750gl-25.12.7-r1-initramfs-kernel.bin tftp/ram.bin
   cp rb750gl-25.12.7-r1-sysupgrade.bin http/upgrade.bin
   cp check-nand.sh http/
   sudo dnsmasq -d -i "$ETH" --bind-interfaces -p 0 --bootp-dynamic \
     --dhcp-range=192.168.1.50,192.168.1.100,4h \
     --enable-tftp --tftp-root="$PWD/tftp" --dhcp-boot=ram.bin
   ```

2. Select a one-time Ethernet boot in [RouterBOOT](https://help.mikrotik.com/docs/spaces/ROS/pages/40992878/RouterBOARD) with BOOTP, followed by NAND on the next boot. On a working RouterOS installation the corresponding boot device is `try-ethernet-once-then-nand`. Stop dnsmasq after the transfer and loader banner. Move the cable to ether2. Start the workstation HTTP server.

   ```sh
   python3 -m http.server 8750 --bind 192.168.1.254 --directory http
   ```

3. Use the RAM system's serial console. Confirm that the boot log is from the new RAM image, not a fallback to NAND. Check serial output for the chip ID, the successful Hamming self-test and any errors. Different units may have different factory bad blocks.

   ```sh
   ubus call system board
   cat /etc/rb750gl-release
   cat /proc/mtd
   dmesg | grep -Ei 'NAND|Hamming|bad eraseblock|RouterBOOT'
   ls /sys/class/ubi
   wget -O /tmp/check-nand.sh http://192.168.1.254:8750/check-nand.sh
   sha256sum /tmp/check-nand.sh
   ```

   Compare the hash with the verified `check-nand.sh` entry. Run `sh /tmp/check-nand.sh` only after it matches. Require protected `booter`, `kernel`, and **ubi-install** with UBI detached. If the check fails, stop and save the serial log. A RAM-only test ends here. Power down and remove the boot server to return to the existing NAND installation.

4. To prepare a clean install, fetch the **sysupgrade** file into RAM and compare its hash with the corresponding entry in the signed checksum file.

   ```sh
   wget -O /tmp/upgrade.bin http://192.168.1.254:8750/upgrade.bin
   sha256sum /tmp/upgrade.bin
   ```

   After the hash matches, require `sysupgrade -n -T /tmp/upgrade.bin` to succeed. This is a validation only. Never use `-F`.

5. **This next command replaces the installed system and discards existing settings.** Only after all checks pass, from the RAM console, run `sysupgrade -n /tmp/upgrade.bin`. Leave power connected until reboot completes. Stop the HTTP server. Boot NAND with the cable on ether2. Set a password with `passwd` and check [LuCI](https://192.168.1.1/). Expect a new SSH identity and self-signed HTTPS certificate. Reapply settings selectively.

### Upgrade from this 25.12.7 port

Use the sysupgrade file only. Keep an off-device backup and serial access. Verify your running firmware supports this board and the correct YAFFS ECC mode. The **running** installer controls the write. Earlier experimental builds lack the new preflight, so run the verified `check-nand.sh` separately. NAND boot should show `ubi` instead of `ubi-install`.

Transfer the verified sysupgrade file to `/tmp/upgrade.bin` over SSH or the isolated link. Recheck its SHA-256. Run `sysupgrade -T /tmp/upgrade.bin`. Only after validation succeeds, use `sysupgrade /tmp/upgrade.bin` to preserve settings. Keep the existing LAN address in mind. Saved files may include old SSH authorizations and feed overrides. Review these after reboot. Manually installed packages generally need reinstalling.

### Recovery

If NAND fails to boot, stop and save the serial log. Re-enter one-time Ethernet boot and retry only the RAM procedure with a known working image. Inspect flash detection and the backup before any further writes. Do not copy raw flash between units or erase the booter. The safety checks cannot prevent power loss, NAND failure or selection of the wrong physical board.

## Offline kernel packages

After verifying the archive, extract it on a trusted workstation at 192.168.1.254. Serve only the extracted directory.

```sh
mkdir -p offline
tar xzf rb750gl-25.12.7-r1-kmods.tar.gz -C offline
python3 -m http.server 8750 --bind 192.168.1.254 --directory offline
```

From the matching release on the router, substitute the actual server address if needed.

```sh
feed=http://192.168.1.254:8750/kmods/25.12.7-r1/packages.adb
apk --no-cache --repositories-file /dev/null -X "$feed" add kmod-sched-cake
```

This mirror also includes the WireGuard packages. Substitute `luci-proto-wireguard` for `kmod-sched-cake` to install them. Other userspace applications use the official feeds. Stop the server after use.
