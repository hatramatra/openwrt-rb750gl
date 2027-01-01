# RB750GL · OpenWrt 25.12.7 community build 4

**r4 adds support for 128 MiB Toshiba raw SLC NAND** (`98 f1 00 15 72 14 02`). The same images also support Samsung 64 MiB (`ec:76`) and Toshiba 128 MiB BENAND (`98 f1 80 15 f2 16 08`).

The driver logs the full NAND ID. The installer checks the Toshiba variant and refuses images that lack support for it. A development build passed clean installation, cold boot and a settings-preserving reinstall on one raw SLC router. The exact release images still need hardware testing.

This is an experimental community port. Check the physical RB750GL label, back up your device and have a recovery method ready. **Do not install r1 through r3 on raw SLC.**

- **First install, including migration from 19.07** — boot the initramfs image over BOOTP/TFTP. Inspect the NAND and verify the checksum before running the separate sysupgrade archive from RAM. A clean install erases existing settings.
- **Existing 25.12.7 community installation** — follow the native upgrade procedure. Back up the device off-router and run the standalone check on builds that predate the guard.
- **Packages** — LuCI HTTPS included. WireGuard is optional. Reinstall optional packages after upgrading. Check that both signed community feeds point to r4 after upgrading. Remove manually added stock ath79/mikrotik feeds and keep the official mips_24kc feeds.

[Installation and recovery](https://github.com/hatramatra/openwrt-rb750gl/blob/25.12.7-r4/INSTALL.md) · [Sources](https://github.com/hatramatra/openwrt-rb750gl/tree/25.12.7-r4) · [Report results](https://github.com/hatramatra/openwrt-rb750gl/issues)

Use only the two named .bin files for firmware. Never force sysupgrade. The checksum signature uses the project release key with fingerprint `AC6980E933815AFEE84C2BDE1627BB21D4B4080E`.
