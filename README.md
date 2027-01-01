# OpenWrt for the MikroTik RB750GL

Still using a five-port MikroTik RB750GL, or have one sitting in a drawer? This community port lets you run **OpenWrt 25.12.7** on it. You can try the web interface, check the Ethernet ports and inspect the flash from a temporary RAM boot before deciding whether to replace the installed system.

**Experimental community build 25.12.7-r4.** Development builds ran on three RB750GLs, one with each supported NAND type. The exact public images still need hardware testing. This project is independent of MikroTik and OpenWrt.

[Installation guide](INSTALL.md) · [Firmware releases](https://github.com/hatramatra/openwrt-rb750gl/releases) · [Build from source](BUILD.md) · [Test coverage](TESTING.md)

## Will it work on my router?

Check the **physical label** for **RB750GL**. The RB750, RB750r2 (hEX lite) and RB750Gr3 (hEX) are different devices. Some RB750GL bootloaders report `750Gr3`, so the bootloader name alone can be misleading.

The supported board has an Atheros AR7242 processor, 64 MiB of RAM and five gigabit Ethernet ports. The installer supports **64 MiB Samsung NAND** (`ec:76`), **128 MiB Toshiba BENAND** (`98 f1 80 15 f2 16 08`) and **128 MiB Toshiba raw SLC** (`98 f1 00 15 72 14 02`). Use the same r4 images for all three chips. Run the [NAND check](INSTALL.md#try-openwrt-in-ram) from RAM before installing. Other Toshiba chips can share the first two ID bytes. If the NAND check fails, stop and [report the result](https://github.com/hatramatra/openwrt-rb750gl/issues).

## Where should I start?

| What's on your router? | Next step |
| --- | --- |
| RouterOS, another firmware, or an unknown installation | [Try OpenWrt in RAM](INSTALL.md#try-openwrt-in-ram). Have a recovery plan before writing to flash. |
| OpenWrt 19.07 | Back up your settings and [start with a RAM boot](INSTALL.md#try-openwrt-in-ram). The old NAND installer cannot write this image safely. |
| An earlier build of this 25.12.7 port | Follow the [native upgrade instructions](INSTALL.md#upgrade-an-existing-community-installation). |

Look for the two `.bin` files under **Assets** on the [Releases page](https://github.com/hatramatra/openwrt-rb750gl/releases). If you see only source archives, the firmware downloads aren't available yet. Never flash a source archive or use the RAM image with sysupgrade.

## What do I get?

- **Ether1** is the DHCP WAN port. It also receives the temporary boot image.
- **Ether2–5** form the LAN. On a clean install, connect here and open [LuCI over HTTPS](https://192.168.1.1/). Set a root password before connecting upstream.
- **VLANs** use the AR8327 switch and `swconfig`. Ports in the same VLAN switch traffic in hardware. Routing between VLANs uses the 400 MHz CPU, so expect lower throughput than the gigabit link speed.
- **Extra packages** install through LuCI or `apk`. The [signed target and kernel feeds](https://hatramatra.github.io/openwrt-rb750gl/) are already configured. These include the runtime libraries required by ZeroTier. With Internet access, run `apk update` and [install the packages you need](INSTALL.md#install-packages).

## Help test another board

A RAM-only test is useful even if you never install to NAND. [Open an issue](https://github.com/hatramatra/openwrt-rb750gl/issues) with the model on the label, RouterBOOT version, build version, NAND ID, check result and which ports worked. Redact device identifiers, addresses and credentials. Keep backups and raw flash dumps private.

[Source and build instructions](BUILD.md) · [Licensing](COPYING) · Based on [OpenWrt v25.12.7](https://github.com/openwrt/openwrt/tree/v25.12.7)

OpenAI Codex assisted with development, testing and documentation.
