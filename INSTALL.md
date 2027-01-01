# Install OpenWrt on a MikroTik RB750GL

**Check the case label first.** Use these images only on an **RB750GL**. The model reported by a booted image comes from its device tree and cannot confirm the physical model.

- **First time or coming from OpenWrt 19.07?** [Get the files](#get-the-files), then [try OpenWrt in RAM](#try-openwrt-in-ram). You can stop there without replacing the installed system.
- **Already running this 25.12.7 community port?** [Verify the download](#get-the-files), then [upgrade in place](#upgrade-an-existing-community-installation).
- **Already installed?** [Install packages](#install-packages) directly from the configured feeds.

## Get the files

Open [GitHub Releases](https://github.com/hatramatra/openwrt-rb750gl/releases) and expand **Assets** for `25.12.7-r4`. If the files below are missing, wait for the firmware assets or [build from source](BUILD.md). GitHub's automatic source archives cannot be flashed.

| Download | When to use it |
| --- | --- |
| `rb750gl-25.12.7-r4-initramfs-kernel.bin` | First boot over Ethernet. Runs in RAM. |
| `rb750gl-25.12.7-r4-sysupgrade.bin` | Permanent installation or upgrade. Skip for a RAM-only test. |
| `check-nand.sh` | Read-only hardware check for this port. |
| `SHA256SUMS` and `SHA256SUMS.asc` | Verify the downloads. |

You can skip the kernel package archive for normal use. Packages are available online.

Save the [release verification key](https://raw.githubusercontent.com/hatramatra/openwrt-rb750gl/main/release-key.asc) as `release-key.asc` in the same directory. Check its fingerprint independently before trusting it. The project key fingerprint is `AC69 80E9 3381 5AFE E84C 2BDE 1627 BB21 D4B4 080E`.

On Linux, verify the signature and checksums from the download directory.

```sh
gpg --show-keys --with-fingerprint release-key.asc
gpg --dearmor < release-key.asc > release-key.gpg
gpgv --keyring "$PWD/release-key.gpg" SHA256SUMS.asc SHA256SUMS
sha256sum --ignore-missing -c SHA256SUMS
```

Require a good signature and an `OK` for **each file you intend to use**. The last command skips files you did not download.

## Try OpenWrt in RAM

You need a Linux computer with Ethernet, dnsmasq, Python 3 and a way to select one-time Ethernet boot in RouterBOOT. A serial console at **115200 baud, 8N1** helps diagnose boot failures. You can also check a successful RAM boot over SSH. If you cannot confirm the boot and flash checks, stop before installation.

### 1. Serve the RAM image from your computer

Disconnect the router from other networks. Connect your computer directly to **ether1**. Give the computer's Ethernet interface the static address `192.168.1.254/24`. Use `ip -br link` to find its name. Run the following in the verified download directory, replacing `enxYOURINTERFACE` with that name.

```sh
ETH=enxYOURINTERFACE
mkdir -p tftp http
cp rb750gl-25.12.7-r4-initramfs-kernel.bin tftp/ram.bin
cp check-nand.sh http/
sudo dnsmasq -d -i "$ETH" --bind-interfaces -p 0 --bootp-dynamic \
  --dhcp-range=192.168.1.50,192.168.1.100,4h \
  --enable-tftp --tftp-root="$PWD/tftp" --dhcp-boot=ram.bin
```

### 2. Boot on ether1, then move to ether2

Select a one-time Ethernet boot in [RouterBOOT](https://help.mikrotik.com/docs/spaces/ROS/pages/40992878/RouterBOARD) using BOOTP, with NAND on the next boot. On RouterOS the boot device setting is `try-ethernet-once-then-nand`.

Watch for dnsmasq to send `ram.bin` and, if connected, for the loader banner on serial. A completed transfer alone does not confirm a successful boot. Stop dnsmasq with Ctrl-C and move the cable to **ether2**. Keep the computer's static address. Start the file server on the computer.

```sh
python3 -m http.server 8750 --bind 192.168.1.254 --directory http
```

### 3. Check the router

On the isolated cable, allow a few minutes for startup. Use the serial console or connect with `ssh root@192.168.1.1`. A fresh RAM boot generates new host keys. Confirm the physical connection before trusting a changed key.

On the router, inspect the boot and download the check script. Confirm `rootfs_type` is `initramfs` before proceeding.

```sh
ubus call system board
cat /etc/rb750gl-release
cat /proc/mtd
dmesg | grep -Ei 'NAND|Hamming|bad eraseblock|RouterBOOT'
ls /sys/class/ubi
wget -O /tmp/check-nand.sh http://192.168.1.254:8750/check-nand.sh
sha256sum /tmp/check-nand.sh
```

Compare the hash with the verified `check-nand.sh` entry in `SHA256SUMS`. Only if it matches, run `sh /tmp/check-nand.sh`.

| Check | Expected for a RAM boot |
| --- | --- |
| Release | RB750GL community build 25.12.7-r4 |
| NAND (one of three) | Samsung `ec:76`, 64 MiB, 16 KiB eraseblocks, 512-byte pages, 16-byte spare area |
| | Toshiba BENAND `98 f1 80 15 f2 16 08`, 128 MiB, 128 KiB eraseblocks, 2048-byte pages, 64-byte spare area |
| | Toshiba raw SLC `98 f1 00 15 72 14 02`, 128 MiB, 128 KiB eraseblocks, 2048-byte pages, 64-byte spare area |
| ECC | Hamming RAM self-test passed |
| Partitions | Protected `booter`, writable `kernel` and `ubi-install` |
| UBI | No attached `ubi0` device |
| Check script | `RB750GL NAND driver and partition layout verified.` |

On Toshiba, compare all seven bytes in the `RB750GL NAND ID` log line. The chips share the prefix `98 f1` and have different ECC requirements.

- **BENAND** uses 8-bit ECC per 512 bytes. An early warning about weak 1-bit ECC can appear before the driver enables BENAND. Confirm the final driver message names Toshiba BENAND and the check passes.
- **Raw SLC** uses software Hamming ECC, 1 bit per 256 bytes. Confirm the driver reports `Toshiba raw SLC` and the check passes. **Only r4 and later builds with explicit raw SLC support can run on this chip.**

Use r4 for both the RAM boot and the sysupgrade file. Never install r1 on either Toshiba.

**Stop if a check fails.** A partition named `ubi` instead of `ubi-install` indicates the persistent layout. Factory bad-block positions can vary between units. Save the serial log or `dmesg` output if the chip differs or there are unexplained errors.

You can now try [LuCI](https://192.168.1.1/) and test LAN ports. **To finish a RAM-only test**, stop the file server, power down and boot from NAND. Changes made in the RAM system disappear on reboot.

## Install to NAND

Continue only from the verified RAM boot above. Have stable power, an off-device backup from this unit and a tested recovery method. Serial access is strongly recommended. A settings archive alone cannot restore NAND or RouterOS.

**Never run the new image through OpenWrt 19.07's sysupgrade.** Its NAND writer expects a different format. Discarding settings or forcing the upgrade cannot fix that mismatch.

1. On the computer, open a second terminal in the same download directory. Leave the file server running. Copy the verified installation image into the served directory.

   ```sh
   cp rb750gl-25.12.7-r4-sysupgrade.bin http/upgrade.bin
   ```

2. On the router, download it into RAM and compare the hash with the signed entry for `rb750gl-25.12.7-r4-sysupgrade.bin`.

   ```sh
   wget -O /tmp/upgrade.bin http://192.168.1.254:8750/upgrade.bin
   sha256sum /tmp/upgrade.bin
   ```

3. After the hash matches, run `sysupgrade -n -T /tmp/upgrade.bin`. This checks the image without installing it. Stop on any failure. Never use `-F`.

4. **The following command replaces the installed system and erases its settings.** Run it only when you are ready to write NAND.

   ```sh
   sysupgrade -n /tmp/upgrade.bin
   ```

5. Keep power connected. Stop the workstation HTTP server and let the router boot from NAND. Leave the cable on ether2. Set a root password with `passwd` on serial or through [LuCI](https://192.168.1.1/) before connecting ether1 upstream. Expect new SSH host keys and a self-signed HTTPS certificate. Reapply settings selectively.

## Upgrade an existing community installation

This path covers Samsung boards running r1 through r3 and Toshiba BENAND boards running r2 or r3. For a first installation, including Toshiba raw SLC, start with the r4 RAM boot. Back up your configuration off the router, record installed packages and keep serial access available. The **running firmware** supplies the installer, so run the verified standalone NAND check even if the new image includes one. Expect `ubi` on an installed system.

Copy the verified `check-nand.sh` and sysupgrade image to the router as `/tmp/check-nand.sh` and `/tmp/upgrade.bin`. These Linux commands use OpenSSH. Replace the address if you changed the LAN subnet.

```sh
router=192.168.1.1
scp -O check-nand.sh "root@$router:/tmp/check-nand.sh"
scp -O rb750gl-25.12.7-r4-sysupgrade.bin "root@$router:/tmp/upgrade.bin"
ssh "root@$router"
```

On the router, run `sha256sum /tmp/check-nand.sh /tmp/upgrade.bin` and compare both hashes with the signed entries. Then run the checks.

```sh
sh /tmp/check-nand.sh && sysupgrade -T /tmp/upgrade.bin
```

If both pass, run `sysupgrade /tmp/upgrade.bin` to upgrade with settings preserved. Reconnect at your existing LAN address. Check that `/etc/apk/repositories.d/distfeeds.list` contains both `packages/25.12.7-r4/packages.adb` and `kmods/25.12.7-r4/packages.adb`. Remove any previously added official `targets/ath79/mikrotik/` feed entries from `/etc/apk/repositories.d/` before running `apk update`. Keep the official mips_24kc feeds and reinstall optional packages. If your remote access depends on an optional package, arrange local access first.

## Install packages

The r4 firmware includes the signing key and [GitHub Pages feeds](https://hatramatra.github.io/openwrt-rb750gl/) for target packages and kernel modules. The official OpenWrt mips_24kc feeds supply the remaining applications and libraries.

**Keep the feeds matched to the installed firmware.** The stock target feed carries a different kernel and a version of `yafut` without the RB750GL NAND fixes. Upgrade the firmware to r4 before using the r4 feeds. Use sysupgrade for system updates. Avoid `apk upgrade --available`, which can replace installed packages even at the same version.

Connect ether1 to the Internet, check the router's clock and refresh the package lists. This example searches for traffic schedulers.

```sh
apk update
apk search 'kmod-sched-*'
```

For example, `apk add kmod-sched-cake` installs the CAKE scheduler module. You can also use **System → Software** in LuCI. If APK reports a kernel mismatch, check `apk list --installed kernel` and `cat /etc/apk/repositories.d/distfeeds.list`. Use the feed for your exact build and keep signature checks enabled.

<details>
<summary>Optional offline installation with a local package mirror</summary>

For an isolated network, download and verify `rb750gl-25.12.7-r4-feeds.tar.gz` from the same release. Serve the archive contents from a workstation at 192.168.1.254.

```sh
mkdir -p offline
tar xzf rb750gl-25.12.7-r4-feeds.tar.gz -C offline
python3 -m http.server 8750 --bind 192.168.1.254 --directory offline
```

On the router, use the local mirror for this installation.

```sh
mirror=http://192.168.1.254:8750
apk --no-cache --repositories-file /dev/null \
    -X "$mirror/packages/25.12.7-r4/packages.adb" \
    -X "$mirror/kmods/25.12.7-r4/packages.adb" add kmod-sched-cake
```

The archive contains both community feeds. Packages from the official OpenWrt feeds may still need Internet access. Stop the server with Ctrl-C when finished.

</details>

## Recovery

If NAND fails to boot, save the serial log. Re-enter one-time Ethernet boot with a known working RAM image and inspect flash detection before any further writes. Never copy raw flash between units or erase the booter. The checks cannot prevent power loss, NAND failure or selection of the wrong physical board.
