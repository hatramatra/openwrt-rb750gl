# RB750GL · OpenWrt 25.12.7 community build 3

Experimental prerelease for the MikroTik RB750GL with Samsung 64 MiB NAND (`ec:76`) or Toshiba 128 MiB BENAND (`98 f1 80 15 f2 16 08`). This is a community port based on the 25.12.7 release. It has not been accepted upstream. Test the RAM image first and keep a serial recovery path.

r3 adds a signed repository for all 179 ath79/mikrotik target packages, including the libraries needed by ZeroTier. The kernel, modules and patched NAND utilities come from the same RB750GL build. The offline archive now contains both community feeds.

**Upgrading from r1 or r2?** Remove any manually added stock ath79/mikrotik feed entries and check the installed feed URLs after upgrading. Keep the official mips_24kc feeds. Use sysupgrade for firmware updates.

- **First install, including migration from 19.07** — boot the initramfs image over BOOTP/TFTP. Inspect the NAND and verify the checksum before running the separate sysupgrade archive from RAM. A clean install erases existing settings.
- **Existing 25.12.7 community installation** — follow the native upgrade procedure. Back up the device off-router and run the standalone check on builds that predate the guard.
- **Packages** — LuCI HTTPS included. WireGuard is optional. Reinstall optional packages after upgrading. Both community feeds are versioned and signed.

[Installation and recovery](https://github.com/hatramatra/openwrt-rb750gl/blob/25.12.7-r3/INSTALL.md) · [Sources](https://github.com/hatramatra/openwrt-rb750gl/tree/25.12.7-r3) · [Report results](https://github.com/hatramatra/openwrt-rb750gl/issues)

Use only the two named .bin files for firmware. Never force sysupgrade. The checksum signature uses the project release key with fingerprint `AC6980E933815AFEE84C2BDE1627BB21D4B4080E`.
