#!/bin/bash
# Test the resolver on a disposable copy of the release APK database.
set -euo pipefail
tree=$(realpath "${1:-openwrt}")
indexes=$(realpath "$2")
cd "$(dirname "$0")/.."
tag=$(awk '{print $NF}' rb750gl-release)
apk=$tree/staging_dir/host/bin/apk
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
img=$tree/bin/targets/ath79/mikrotik/openwrt-ath79-mikrotik-mikrotik_routerboard-750gl-squashfs-sysupgrade.bin
tar xOf "$img" sysupgrade-mikrotik_routerboard-750gl/root > "$tmp/root.img"
root=$tmp/root
"$tree/staging_dir/host/bin/unsquashfs4" -no-progress -no-xattrs -d "$root" "$tmp/root.img" etc/apk lib/apk >/dev/null
feeds=$root/etc/apk/repositories.d/distfeeds.list
cmp "$feeds" distfeeds.list
{
    for name in packages kmods; do
        echo "$PWD/docs/$name/$tag/packages.adb"
    done
    for name in base luci packages; do
        echo "$indexes/$name/packages.adb"
    done
} >"$feeds"
mapfile -t files < "$feeds"
"$apk" --keys-dir "$root/etc/apk/keys" verify "${files[@]}"
simulate() {
    "$apk" --root "$root" --arch mips_24kc --no-network --simulate "$@"
}
for opts in '' '--available'; do
    simulate upgrade $opts > "$tmp/plan"
    cat "$tmp/plan"
    if grep -E ' (base-files|kernel|yafut|kmod-[^ ]+) ' "$tmp/plan"; then
        echo 'Unexpected firmware-specific package change' >&2
        exit 1
    fi
done
simulate add zerotier kmod-sched-cake wireguard-tools luci-proto-wireguard
while read -r name; do
    simulate add "$name" >/dev/null || { echo "Cannot resolve $name" >&2; exit 1; }
done <target-packages.txt
echo 'All target packages resolved individually.'
