# RB750GL · OpenWrt 25.12.7 community build 1

Experimental prerelease for the MikroTik RB750GL with Samsung ec:76 NAND. This is a community port based on the 25.12.7 release. It has not been accepted upstream. Test the RAM image first and keep a serial recovery path.

- **First install, including migration from 19.07** — boot the initramfs image over BOOTP/TFTP. Inspect the NAND and verify the checksum before running the separate sysupgrade archive from RAM. A clean install erases existing settings.
- **Existing 25.12.7 community installation** — follow the native upgrade procedure. Back up the device off-router and run the standalone check on builds that predate the guard.
- **Packages** — LuCI HTTPS included. WireGuard is optional. Reinstall optional packages after upgrading. The package feed is versioned and signed.

[Installation and recovery](https://github.com/hatramatra/openwrt-rb750gl/blob/25.12.7-r1/INSTALL.md) · [Sources](https://github.com/hatramatra/openwrt-rb750gl/tree/25.12.7-r1) · [Report results](https://github.com/hatramatra/openwrt-rb750gl/issues)

Use only the two named .bin files for firmware. Never force sysupgrade. The checksum signature uses the project release key with fingerprint `AC6980E933815AFEE84C2BDE1627BB21D4B4080E`.
