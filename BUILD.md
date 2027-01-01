# Build and release notes

The base is OpenWrt v25.12.7, commit `9b2171e9c4934faed2e074f9075c26686b55b505`. The diff in `rb750gl.patch` includes the RouterBOOT handoff, DTS, switch configuration, GPIO NAND and ECC handling, YAFFS support and upgrade checks. The packages and LuCI feed revisions are pinned in `feeds.conf`.

## Local build

Use a normal user with [OpenWrt build prerequisites](https://openwrt.org/docs/guide-developer/toolchain/install-buildsystem), Git, Python 3 and OpenSSL. Run from this repository's root with an empty `openwrt/` path.

```sh
JOBS=2 ./scripts/build.sh
bash scripts/test-upgrade.sh openwrt/bin/targets/ath79/mikrotik/*750gl*sysupgrade.bin
```

The build script fetches the source, applies the patch and builds both firmware images and both package sets. Expect a long first build. Files appear in `openwrt/bin/targets/ath79/mikrotik/`. Local builds use a new APK trust root and omit both hosted community feeds. The official userspace feeds remain enabled. Do not copy lab overlays into the build. Fresh builds have different signing keys and need not be byte-identical.

## Package selection

`target-packages.txt` lists the 179 names from the [25.12.7 ath79/mikrotik index](https://downloads.openwrt.org/releases/25.12.7/targets/ath79/mikrotik/packages/). Build the packages from the patched source tree. The names match the upstream selection while the versions and contents can differ, especially for `kernel`, `base-files` and `yafut`. Optional packages use `=m` so they stay out of the flash image. The target selection includes Jool, which also adds its kernel module. QoSify needs the LLVM BPF toolchain. OpenWrt builds that toolchain if no compatible prebuilt toolchain is present.

## NAND guard

The kernel requires the Samsung two-byte ID or one of the two full seven-byte Toshiba IDs, geometry, marker position, idle GPIO state, bad-block table and a passing in-memory Hamming self-test before registering MTD. The platform upgrade hook checks the bound driver and the sizes, offsets, flags, NAND type and ECC geometry for all three partitions. It returns 74 on failure during image validation, which this OpenWrt version marks non-forceable. It checks again before the first YAFFS write. The normal image metadata checks still apply. Toshiba also requires a healthy kernel partition, the matching image marker (`rb750gl_benand` for 8/512 ECC or `rb750gl_toshiba_raw` for 1/256 ECC) and a kernel of at most 3,350,528 bytes to leave space for YAFFS2. The installer compares the kernel readback with the archive before changing UBI. Power loss during kernel replacement can still require TFTP recovery.

The tests redirect sysfs in a temporary copy of the handler and stub all writers. They exercise both partition names, missing and malformed fields, unexpected partitions, and forced entry into the write path. This simulation does not establish compatibility with untested chips. The standalone script is for previously installed builds of this port. Keep its checks in sync with platform.sh.

## Release maintainers

Keep signing secrets in a backed-up directory outside this repository. Invoke the build with an absolute `APK_SIGNING_KEY` path to the release private key. The public key must match `public-key.pem`. For the release stage use a GPG home containing the dedicated signing key identified in INSTALL.md.

```sh
./scripts/release.sh openwrt
```

This checks the firmware and generates signed feeds in `docs/packages/25.12.7-r4/` and `docs/kmods/25.12.7-r4/` plus the release assets in `out/25.12.7-r4/`. For a new feed it verifies input APK indexes, signs individual local copies of the build packages and verifies the resulting files and index. No unsigned package installation is required. Release builds should use a fresh output directory. Never replace a published feed with a different ABI or signing key. Choose a new versioned path for the next release.

Keep private keys, backups, logs, lab builds, and build directories outside version control. Review the exact public file list. Publish the source with the corresponding binaries and preserve matching source archives and licensing information. Configure GitHub Pages from main /docs with HTTPS. Verify the served index and a package from a client before announcing the prerelease. Upload the contents of the versioned output directory as release assets against the matching tag. Do not flash GitHub-generated source archives.
