#!/bin/bash
# Stage signed target and kernel feeds without changing the build outputs.
set -euo pipefail
tree=$(realpath "${1:-openwrt}")
cd "$(dirname "$0")/.."
root=$PWD
cd "$tree"
apk=$PWD/staging_dir/host/bin/apk
src=$PWD/bin/targets/ath79/mikrotik/packages
kernel=( "$src"/kernel-*.apk )
[[ ${#kernel[@]} == 1 && -f ${kernel[0]} ]]
version=$(basename "${kernel[0]}" .apk)
tag=$(awk '{print $NF}' "$root/rb750gl-release")
out=$root/docs/kmods/$tag
target=$root/docs/packages/$tag
cmp public-key.pem "$root/public-key.pem"
mkdir -p "$root/docs/kmods" "$root/docs/packages" "$root/out"
[[ ! -e $out && ! -e $target ]] || { echo "Feed already exists for $tag" >&2; exit 1; }
tmp=$(mktemp -d "$root/out/.feeds.XXXXXXXX")
mkdir "$tmp/kmods" "$tmp/packages"
trap 'rm -rf "$tmp"' EXIT
"$apk" --keys-dir "$PWD" verify "$src/packages.adb"
names=$("$apk" adbdump --format json "$src/packages.adb" | python3 -c '
import json, sys
for p in json.load(sys.stdin)["packages"]:
    if p["name"].startswith("kmod-"):
        if "kernel="+sys.argv[1] not in p.get("depends", []):
            sys.exit("Unexpected kernel dependency: "+p["name"])
        print(p["name"])
' "${version#kernel-}")
[[ -n $names ]]
mapfile -t modules <<< "$names"
[[ ${#modules[@]} == 1057 ]] || { echo "Unexpected kmod count" >&2; exit 1; }
"$apk" --keys-dir "$PWD" --arch mips_24kc --repositories-file /dev/null \
    -X "$src/packages.adb" fetch -o "$tmp/kmods" "${modules[@]}"
mapfile -t packages < "$root/target-packages.txt"
[[ ${#packages[@]} == 179 ]]
"$apk" --keys-dir "$PWD" --arch mips_24kc --repositories-file /dev/null \
    -X "$src/packages.adb" fetch -o "$tmp/packages" "${packages[@]}"
for feed in base luci; do
    idx="$PWD/bin/packages/mips_24kc/$feed/packages.adb"
    "$apk" --keys-dir "$PWD" verify "$idx"
    if [[ $feed == base ]]; then
        extras=(wireguard-tools ip-tiny resolveip)
    else
        extras=(luci-proto-wireguard)
    fi
    "$apk" --keys-dir "$PWD" --arch mips_24kc --repositories-file /dev/null \
        -X "$idx" fetch -o "$tmp/kmods" "${extras[@]}"
done
# OpenWrt signs the input indexes. Sign the individual APK copies too.
for dir in "$tmp/packages" "$tmp/kmods"; do
    for pkg in "$dir"/*.apk; do
        "$apk" adbsign --allow-untrusted --sign-key "$PWD/private-key.pem" "$pkg"
    done
    "$apk" --keys-dir "$PWD" verify "$dir"/*.apk
    "$apk" --keys-dir "$PWD" mkndx --sign-key "$PWD/private-key.pem" \
        --output "$dir/packages.adb" "$dir"/*.apk
    "$apk" --keys-dir "$PWD" verify "$dir/packages.adb"
done
mv -T "$tmp/packages" "$target"
mv -T "$tmp/kmods" "$out"
echo "Staged ${#packages[@]} target packages and ${#modules[@]} kmods plus WireGuard tools"
