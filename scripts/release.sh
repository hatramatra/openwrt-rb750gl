#!/bin/bash
# Stage a release locally. No upload or flash operation.
set -euo pipefail
tree=$(realpath "${1:-openwrt}")
cd "$(dirname "$0")/.."
repo=$PWD
tag=$(awk '{print $NF}' rb750gl-release)
target=$tree/bin/targets/ath79/mikrotik
imgs=$target/openwrt-ath79-mikrotik-mikrotik_routerboard-750gl
feed=docs/kmods/$tag
core=docs/packages/$tag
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
for dir in "$feed" "$core"; do
    "$apk" --keys-dir "$repo" verify "$dir/packages.adb" "$dir"/*.apk >/dev/null
done
"$apk" adbdump --format json "$feed/packages.adb" | python3 -c '
from pathlib import Path
import sys,json,re,subprocess
feed,manifest,config,core,apk=map(Path,sys.argv[1:])
version=re.search(r"^kernel - (.*)$",manifest.read_text(),re.M)[1]
packages=json.load(sys.stdin)["packages"]
selected=set(re.findall(r"^CONFIG_PACKAGE_(kmod-.*)=[my]$",config.read_text(),re.M))
extras={"wireguard-tools","ip-tiny","resolveip","luci-proto-wireguard"}
if len(packages)!=1061 or selected|extras!={p["name"] for p in packages}: sys.exit("module selection mismatch")
target=json.loads(subprocess.check_output([apk,"adbdump","--format","json",core/"packages.adb"]))["packages"]
names=Path("target-packages.txt").read_text().splitlines()
if len(names)!=179 or sorted(p["name"] for p in target)!=names: sys.exit("target selection mismatch")
installed=dict(line.split(" - ",1) for line in manifest.read_text().splitlines())
for directory,index in [(feed,packages),(core,target)]:
    expected={"packages.adb"}
    for p in index:
        if p["name"] in selected and "kernel="+version not in p["depends"]: sys.exit("wrong kernel")
        if p["name"] in installed and p["version"]!=installed[p["name"]]: sys.exit("firmware mismatch: "+p["name"])
        name=p["name"]+"-"+p["version"]+".apk"
        expected.add(name)
        if (directory/name).stat().st_size != p["file-size"]: sys.exit(name)
    if expected!={x.name for x in directory.iterdir()}: sys.exit("unexpected feed files")
print(len(target),"target packages,",len(selected),"kmods and WireGuard userspace for",version)' "$feed" "$imgs.manifest" "$tree/.config" "$core" "$apk"
mkdir -p out
tmp=$(mktemp -d out/.release.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
base=rb750gl-$tag
cp "$imgs-initramfs-kernel.bin" "$tmp/$base-initramfs-kernel.bin"
cp "$imgs-squashfs-sysupgrade.bin" "$tmp/$base-sysupgrade.bin"
cp "$imgs.manifest" "$tmp/$base.manifest"
cp "$target"/*.buildinfo build.config check-nand.sh public-key.pem "$tmp/"
tar -C docs --sort=name --owner=0 --group=0 -czf "$tmp/$base-feeds.tar.gz" "kmods/$tag" "packages/$tag"
(cd "$tmp" && sha256sum * >SHA256SUMS)
fingerprint=AC6980E933815AFEE84C2BDE1627BB21D4B4080E
gpg --batch --local-user "$fingerprint" --armor --detach-sign "$tmp/SHA256SUMS"
gpg --verify "$tmp/SHA256SUMS.asc" "$tmp/SHA256SUMS"
(cd "$tmp" && sha256sum -c SHA256SUMS)
mv -T "$tmp" "out/$tag"
