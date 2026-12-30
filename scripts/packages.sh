#!/bin/bash
# Stage the exact kernel modules and optional WireGuard userspace packages.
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
out=$root/docs/kmods/25.12.7-r1
cmp public-key.pem "$root/public-key.pem"
mkdir -p "$root/docs/kmods" "$root/out"
[[ ! -e $out ]] || { echo "Already published $out" >&2; exit 1; }
tmp=$(mktemp -d "$root/out/.kmods.XXXXXXXX")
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
[[ ${#modules[@]} == 1056 ]] || { echo "Unexpected kmod count" >&2; exit 1; }
"$apk" --keys-dir "$PWD" --arch mips_24kc --repositories-file /dev/null \
    -X "$src/packages.adb" fetch -o "$tmp" "${modules[@]}"
for feed in base luci; do
    idx="$PWD/bin/packages/mips_24kc/$feed/packages.adb"
    "$apk" --keys-dir "$PWD" verify "$idx"
    if [[ $feed == base ]]; then
        extras=(wireguard-tools ip-tiny resolveip)
    else
        extras=(luci-proto-wireguard)
    fi
    "$apk" --keys-dir "$PWD" --arch mips_24kc --repositories-file /dev/null \
        -X "$idx" fetch -o "$tmp" "${extras[@]}"
done
# OpenWrt signs the input indexes. Sign the individual APK copies too.
for pkg in "$tmp"/*.apk; do
    "$apk" adbsign --allow-untrusted --sign-key "$PWD/private-key.pem" "$pkg"
done
"$apk" --keys-dir "$PWD" verify "$tmp"/*.apk
"$apk" --keys-dir "$PWD" mkndx --sign-key "$PWD/private-key.pem" \
    --output "$tmp/packages.adb" "$tmp"/*.apk
"$apk" --keys-dir "$PWD" verify "$tmp/packages.adb"
mv -T "$tmp" "$out"
echo "Published ${#modules[@]} kmods and WireGuard userspace to $out"
