# Test coverage for 25.12.7-r2

## Hardware

Development builds ran on two RB750GLs. The Samsung 64 MiB board ran r1 and passed the dual-driver read-only test. The Toshiba 128 MiB board completed a clean installation from RAM, a power cycle and a settings-preserving reinstall of the same dual-NAND test build. The kernel and SquashFS matched the input files, the bootloader hash stayed unchanged and no uncorrectable ECC errors were recorded. The reinstall preserved the hostname, network, firewall and SSH host keys.

The exact r2 release images still need hardware testing, including an r1-to-r2 upgrade on Samsung. These results cover one unit per chip. They do not establish NAND durability or recovery after an interrupted write.

## Release checks

The r2 persistent kernel matched the kernel tested on Toshiba byte for byte. The previous r1 platform handler accepted the r2 archive with simulated Samsung partitions. File-backed YAFFS tests recovered the exact kernel after repeated installs on both geometries and after retrying an interrupted Toshiba installation. A simulated readback mismatch stopped before UBI changes. These tests used copies of flash data. A real interruption can leave an unbootable kernel requiring TFTP recovery.

The signed offline archive matched the staged Pages feed. The following checks run during release preparation.

- Inspect both firmware payloads, device trees, protected booter, installer, release label, package feed and trust key.
- Compile the driver checks on the host and exercise all 131,072 Samsung and 65,536 Toshiba page addresses, including the protected boot area and bad-block markers.
- Run the platform handler with mock flash devices. Check both layouts, refusal of unsupported images on Toshiba, kernel readback failure and the RB493G path.
- Verify the signed package index, all 1,060 packages, kernel dependencies and release checksums.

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
