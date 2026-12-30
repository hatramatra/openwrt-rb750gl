# Test coverage for 25.12.7-r1

These checks were performed on the release artifacts before hardware testing.

- Both image payloads were unpacked. They contain the expected device trees, RAM and persistent partition labels, kernel argument loader, patched YAFFS utility, protected booter, installer guard, release feed and public key. Neither image contains a configured network, SSH authorized keys or WireGuard setup. Clean installs require a new password.
- A host C harness compiled the ID and operation predicates from the patched Linux driver. It tested all 65,536 two-byte IDs with the expected geometry, representative geometry mismatches and the write boundaries across all 131,072 NAND pages.
- A mock platform upgrade exercised RAM and persistent layouts, missing and malformed attributes, extra partitions, missing driver, writer failure and the unrelated RB493G path. Rejection cases returned 74 without invoking the mock writer.
- An independent signature check passed for SHA256SUMS. The offline feed matched the staged static site. All 1,060 APK files and the index verified. With the firmware's extracted installed database and trusted keys, APK resolved the optional WireGuard and CAKE packages from a local HTTP server without the official feeds. Selected downloads verified.
- The live GitHub Pages index matched the staged index byte for byte. Using the firmware trust store, APK downloaded and verified five packages from the live feed on a workstation.
- No physical boot or write has been tested with these exact public images. The simulations cannot diagnose electrical differences or validate NAND durability.

## Performance

Sustained `iperf3` measurements on one RB750GL running this community build:

- **LAN switching:** nearly 1 Gbit/s between two LAN ports. The endpoints were laptops connected to ether2 and ether3. This measures switching between LAN ports, not routed throughput.
- **Internet traffic with software flow offloading:** over 400 Mbit/s, reaching about 500 Mbit/s in one direction. The peer was on the upstream network.

To repeat the driver and installer tests after building, run from the project root:

```sh
python3 scripts/test-nand.py openwrt
bash scripts/test-upgrade.sh openwrt/bin/targets/ath79/mikrotik/*750gl*sysupgrade.bin
```

For hardware testing, start with the [RAM-only procedure](INSTALL.md). Record the physical model, bootloader version, NAND ID and geometry, RAM boot success and whether all Ethernet ports work. Confirm the booter stays protected. Test installation only with backups and recovery available. After a successful installation test a power cycle, MAC persistence, LAN and WAN connectivity, package installation and a settings-preserving upgrade. Keep personal device data out of reports.
