#!/bin/bash
# Stage a release locally. No upload or flash operation.
set -euo pipefail
tree=$(realpath "${1:-openwrt}")
cd "$(dirname "$0")/.."
repo=$PWD
tag=25.12.7-r1
target=$tree/bin/targets/ath79/mikrotik
imgs=$target/openwrt-ath79-mikrotik-mikrotik_routerboard-750gl
feed=docs/kmods/$tag
test ! -e out/$tag
cmp "$tree/public-key.pem" public-key.pem
cmp "$tree/feeds.conf" feeds.conf
test "$(git -C "$tree" rev-parse v25.12.7^{commit})" = 9b2171e9c4934faed2e074f9075c26686b55b505
git -C "$tree" diff --binary v25.12.7 | cmp rb750gl.patch -
for name in packages luci; do
    grep -Fq "^$(git -C "$tree/feeds/$name" rev-parse HEAD)" feeds.conf
done
(cd "$target" && sha256sum -c sha256sums)
python3 scripts/verify-images.py "$tree"
python3 scripts/test-nand.py "$tree"
bash scripts/test-upgrade.sh "$imgs-squashfs-sysupgrade.bin" "$tree"
if [ ! -e "$feed" ]; then
    bash scripts/packages.sh "$tree"
fi
apk="$tree/staging_dir/host/bin/apk"
"$apk" --keys-dir "$repo" verify "$feed/packages.adb" "$feed"/*.apk >/dev/null
"$apk" adbdump --format json "$feed/packages.adb" | python3 -c '
from pathlib import Path
import sys,json,re
feed,manifest,config=map(Path,sys.argv[1:])
version=re.search(r"^kernel - (.*)$",manifest.read_text(),re.M)[1]
packages=json.load(sys.stdin)["packages"]
selected=set(re.findall(r"^CONFIG_PACKAGE_(kmod-.*)=[my]$",config.read_text(),re.M))
extras={"wireguard-tools","ip-tiny","resolveip","luci-proto-wireguard"}
if len(packages)!=1060 or selected|extras!={p["name"] for p in packages}: sys.exit("module selection mismatch")
expected={"packages.adb"}
for p in packages:
    if p["name"] in selected and "kernel="+version not in p["depends"]: sys.exit("wrong kernel")
    name=p["name"]+"-"+p["version"]+".apk"
    expected.add(name)
    path=feed/name
    if path.stat().st_size != p["file-size"]: sys.exit(name)
if expected!={x.name for x in feed.iterdir()}: sys.exit("unexpected feed files")
print(len(selected),"kmods and WireGuard userspace for",version)' "$feed" "$imgs.manifest" "$tree/.config"
mkdir -p out
tmp=$(mktemp -d out/.release.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
base=rb750gl-$tag
cp "$imgs-initramfs-kernel.bin" "$tmp/$base-initramfs-kernel.bin"
cp "$imgs-squashfs-sysupgrade.bin" "$tmp/$base-sysupgrade.bin"
cp "$imgs.manifest" "$tmp/$base.manifest"
cp "$target"/*.buildinfo build.config check-nand.sh public-key.pem "$tmp/"
tar -C docs --sort=name --owner=0 --group=0 -czf "$tmp/$base-kmods.tar.gz" "kmods/$tag"
(cd "$tmp" && sha256sum * >SHA256SUMS)
fingerprint=AC6980E933815AFEE84C2BDE1627BB21D4B4080E
gpg --batch --local-user "$fingerprint" --armor --detach-sign "$tmp/SHA256SUMS"
gpg --verify "$tmp/SHA256SUMS.asc" "$tmp/SHA256SUMS"
(cd "$tmp" && sha256sum -c SHA256SUMS)
mv -T "$tmp" "out/$tag"
