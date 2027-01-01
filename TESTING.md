# Test coverage for 25.12.7-r4

## Hardware

Development builds ran on three RB750GLs, one per NAND variant. The Samsung 64 MiB unit ran r1 and passed a read-only test with the dual-NAND driver. The Toshiba BENAND unit passed a clean installation, cold boot and settings-preserving reinstall with the dual-NAND build.

The Toshiba raw SLC unit passed the same sequence with the three-chip development build. The installer rejected r3 before writing. After installation and reinstall, kernel and SquashFS readback matched the image, the bootloader data stayed unchanged and all 992 UBI eraseblocks were healthy. The reinstall preserved the test hostname, network, firewall and three SSH host keys.

The exact r4 release images still need hardware testing. These tests do not establish NAND durability or recovery after a real power interruption during installation.

## Release checks

The r4 persistent kernel matched the kernel tested on the raw SLC router byte for byte. The r1, r2 and r3 platform handlers accepted the r4 archive on simulated layouts supported by each release.

File-backed YAFFS tests cover repeated installs on all three NAND variants and interrupted-write retries on both Toshiba chips. A simulated kernel readback mismatch stopped the installer before UBI changes. A real interruption can leave an unbootable kernel requiring TFTP recovery.

All 179 target packages resolved individually. ZeroTier, WireGuard and CAKE resolved together. Simulated upgrades with and without `--available` retained the RB750GL kernel, modules, base files and patched YAFFS utility. The official application indexes can change over time.

The signed offline archive matched the staged Pages feeds. The following checks run during release preparation.

- Inspect both firmware payloads, device trees, protected booter, installer, release label, package feed and trust key.
- Compile the driver checks on the host and exercise all 131,072 Samsung and 65,536 page addresses on each Toshiba variant, including the protected boot area and bad-block markers.
- Run the platform handler with mock flash devices. Check both layouts, refusal of unsupported images on Toshiba, kernel readback failure and the RB493G path.
- Verify both signed indexes, 179 target packages, 1,057 kernel modules, four optional WireGuard support packages and the release checksums.

To test package resolution after staging the release, save the official 25.12.7 mips_24kc indexes under a local directory as `base/packages.adb`, `luci/packages.adb` and `packages/packages.adb`. Run `scripts/test-feeds.sh openwrt /path/to/indexes`. It verifies signatures, uses a disposable copy of the firmware package database and simulates both upgrade modes and individual installs without changing the router.

## Performance

Sustained `iperf3` measurements on one RB750GL running an earlier build of this port.

- **LAN switching:** nearly 1 Gbit/s between two LAN ports. The endpoints were laptops connected to ether2 and ether3. This measures switching between LAN ports, not routed throughput.
- **Internet traffic with software flow offloading:** over 400 Mbit/s, reaching about 500 Mbit/s in one direction. The peer was on the upstream network.

To repeat the driver and installer tests after building, run from the project root:

```sh
python3 scripts/test-nand.py openwrt
bash scripts/test-upgrade.sh openwrt/bin/targets/ath79/mikrotik/*750gl*sysupgrade.bin
```

For hardware testing, start with the [RAM-only procedure](INSTALL.md). Record the physical model, bootloader version, NAND ID and geometry, RAM boot success and whether all Ethernet ports work. Confirm the booter stays protected. Test installation only with backups and recovery available. After a successful installation test a power cycle, MAC persistence, LAN and WAN connectivity, package installation and a settings-preserving upgrade. Keep personal device data out of reports.
