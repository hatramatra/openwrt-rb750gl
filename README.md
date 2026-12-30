# OpenWrt for the MikroTik RouterBOARD 750GL

**Unofficial community test build 25.12.7-r1** · ath79/mikrotik · Linux 6.12.122

[Releases](https://github.com/hatramatra/openwrt-rb750gl/releases) · [Installation](INSTALL.md) · [Build from source](BUILD.md) · [Test coverage](TESTING.md) · [Report a problem](https://github.com/hatramatra/openwrt-rb750gl/issues)

This port brings the RB750GL to OpenWrt 25.12.7. It supports RouterBOOT network boot, NAND installation, subsequent sysupgrades, VLANs through swconfig, firewall4, LuCI over HTTPS and optional WireGuard packages. The default LAN is 192.168.1.1 on ether2–5. Ether1 is DHCP WAN. Set a root password on the isolated link before connecting upstream.

## Check the model before you start

Only test on **RB750GL**. RB750, RB750Gr3 (hEX) and RB750r2 are different products. The old RouterBOOT string `750Gr3` alone does not identify this board. Check the physical model label. This image supplies its own device tree, so the model shown after boot cannot independently verify the board.

| Part | Supported hardware |
| --- | --- |
| Processor and RAM | Atheros AR7242 at 400 MHz, 64 MiB |
| Ethernet | AR8327, five gigabit ports |
| NAND | Samsung ID `ec:76`, 64 MiB, 16 KiB eraseblocks, 512-byte pages and 16-byte spare area |
| Serial | 115200 baud, 8N1 |

**Start with a RAM boot.** The installer can write flash. Stop if the NAND check fails. Never force sysupgrade. Installing from 19.07 requires a clean installation via RouterBOOT. Keep a working recovery path and a backup from the same unit.

Earlier lab builds completed RAM boot, clean installation, cold boot, settings-preserving upgrades and network tests on one RB750GL. The public images have a separate signing key and no lab SSH authorization. They need independent hardware testing. Different flash chips, other models and recovery to RouterOS have not been tested.

## Packages

The public images have the release APK key and [versioned feeds](distfeeds.list) built in. After the feed is live, check WAN connectivity and time, then run `apk update`. For example, `apk add kmod-sched-cake` installs the optional CAKE module. The repository has 1,056 kmod packages and four optional userspace packages for WireGuard. WireGuard is excluded from the images. Run `apk add luci-proto-wireguard` to install LuCI protocol support, the tools and the kernel module with their dependencies. A preserved VPN configuration needs these packages reinstalled after sysupgrade. Only a subset ships in the firmware. Kernel packages must match the installed kernel package version exactly. Keep signature checks enabled.

An offline mirror is included as a separate download. Extract it on a workstation and serve its parent directory on the isolated LAN. See [offline use](INSTALL.md#offline-kernel-packages).

## Testing and privacy

Feedback from additional boards is useful even without installing to NAND. Report the physical model, boot method, NAND ID and geometry, result of the read-only check, port behaviour and build version. Redact MAC addresses, serial numbers, IP addresses, VPN identities and any credentials from logs. Never upload backups or raw flash dumps.

This project is independent of MikroTik and OpenWrt. The source patch is based on [OpenWrt v25.12.7](https://github.com/openwrt/openwrt/tree/v25.12.7). See [COPYING](COPYING) and the component licenses. OpenAI Codex assisted with development, testing and documentation.
