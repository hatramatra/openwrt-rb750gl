# RB750GL · OpenWrt 25.12.7 community build 2

Experimental prerelease for the MikroTik RB750GL with Samsung 64 MiB NAND (`ec:76`) or Toshiba 128 MiB BENAND (`98 f1 80 15 f2 16 08`). This is a community port based on the 25.12.7 release. It has not been accepted upstream. Test the RAM image first and keep a serial recovery path.

New in r2 — support for Toshiba BENAND, corrected YAFFS reads when the NAND reports corrected bits, and a kernel readback check before replacing UBI on Toshiba. Use the same two images for both supported variants. **Never use r1 on Toshiba.**

Development firmware passed a clean installation, cold boot and settings-preserving reinstall on one Toshiba board. The exact r2 binaries and the Samsung r1-to-r2 upgrade still need hardware testing.

- **First install, including migration from 19.07** — boot the initramfs image over BOOTP/TFTP. Inspect the NAND and verify the checksum before running the separate sysupgrade archive from RAM. A clean install erases existing settings.
- **Existing 25.12.7 community installation** — follow the native upgrade procedure. Back up the device off-router and run the standalone check on builds that predate the guard.
- **Packages** — LuCI HTTPS included. WireGuard is optional. Reinstall optional packages after upgrading. The package feed is versioned and signed.

[Installation and recovery](https://github.com/hatramatra/openwrt-rb750gl/blob/25.12.7-r2/INSTALL.md) · [Sources](https://github.com/hatramatra/openwrt-rb750gl/tree/25.12.7-r2) · [Report results](https://github.com/hatramatra/openwrt-rb750gl/issues)

Use only the two named .bin files for firmware. Never force sysupgrade. The checksum signature uses the project release key with fingerprint `AC6980E933815AFEE84C2BDE1627BB21D4B4080E`.
