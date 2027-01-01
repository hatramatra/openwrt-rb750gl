#!/bin/bash
# Exercise the platform handler with fake MTD names, a mock installer and no devices.
set -eo pipefail
img=$(realpath "$1")
tree=$(realpath "${2:-openwrt}")
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
handler=$tree/target/linux/ath79/mikrotik/base-files/lib/upgrade/platform.sh
# Redirect sysfs paths only in this test copy, never in the installer.
sed "s|/sys/|$tmp/sys/|g" "$handler" > "$tmp/platform.sh"
source "$tmp/platform.sh"
sed -e "s|/sys/|$tmp/sys/|g" -e "s|/tmp/sysinfo/board_name|$tmp/board|" check-nand.sh > "$tmp/check"
echo mikrotik,routerboard-750gl > "$tmp/board"
fwtool() { "$tree/staging_dir/host/bin/fwtool" "$@"; }
jsonfilter() {
    [[ $1 == -s && $3 == -e && $4 == "@.$expected_marker" ]] || return 1
    python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get(sys.argv[2]))' "$2" "${4#@.}"
}
board_name() { echo "$board"; }
find_mtd_index() { if [[ $1 == "$partition" ]]; then echo 2; fi; }
find_mtd_part() { [[ $1 == kernel ]] && echo /mock/mtdblock1; }
nand_do_upgrade() { [[ "$CI_KERNPART" == none && "$CI_UBIPART" == "$partition" ]] && echo ok; }
mtd() { exit 72; }
default_do_upgrade() { exit 73; }
yafut() {
    if [[ $* == '-d /mock/mtd1 -r -i kernel -o -' ]]; then
        cat "${readback:-$tmp/kernel}"
        return
    fi
    touch "$tmp/wrote"
    [[ "$*" == "${options}-d /mock/mtd1 -w -i - -o kernel -m 0755" ]] || exit 74
    cmp - "$tmp/kernel" || exit 75
    return "${failure:-0}"
}
tar -xOf "$img" sysupgrade-mikrotik_routerboard-750gl/kernel > "$tmp/kernel"
board=mikrotik,routerboard-750gl
options='-H '
driver="$tmp/sys/bus/platform/drivers/ams-delta-nand/nand/mtd/mtd0"
mtdroot=$tmp/sys/class/mtd
mkdir -p "$driver" "$mtdroot"/mtd{0,1,2}
fixture() {
    local dir=$mtdroot/mtd$1 field
    shift
    for field in "$@" type=nand erasesize=16384 writesize=512 oobsize=16 ecc_strength=1 ecc_step_size=256; do
        echo "${field#*=}" > "$dir/${field%%=*}"
    done
}
fixture 0 name=booter offset=0 size=262144 flags=0x0
fixture 1 name=kernel offset=262144 size=3932160 flags=0x400
reject() {
    local status=0
    rm -f "$tmp/wrote"
    platform_check_image "$img" 2>"$tmp/error" || status=$?
    [[ $status == 74 ]] && grep -q 'Refusing upgrade' "$tmp/error" || exit 80
    status=0
    platform_do_upgrade "$img" 2>>"$tmp/error" || status=$?
    [[ $status == 74 && ! -e $tmp/wrote ]] || exit 81
}
for partition in ubi-install ubi; do
    fixture 2 name="$partition" offset=4194304 size=62914560 flags=0x400
    sh "$tmp/check"
    CI_UBIPART=ubi
    platform_check_image "$img"
    [[ $(platform_do_upgrade "$img") == ok ]]
done
rmdir "$driver"
reject
mkdir "$driver"
mkdir "$mtdroot/mtd3"
reject
rmdir "$mtdroot/mtd3"
for f in "$mtdroot"/mtd*/*; do
    mv "$f" "$tmp/saved"
    reject
    echo invalid > "$f"
    reject
    mv "$tmp/saved" "$f"
done
partition=absent
if platform_do_upgrade "$img"; then exit 76; fi
partition=ubi
if failure=1 platform_do_upgrade "$img"; then exit 77; fi
options=''
for expected_marker in rb750gl_benand rb750gl_toshiba_raw; do
    if [[ $expected_marker == rb750gl_benand ]]; then
        strength=8 step=512
    else
        strength=1 step=256
    fi
    for dir in "$mtdroot"/mtd{0,1,2}; do
        for field in erasesize=131072 writesize=2048 oobsize=64 ecc_strength=$strength ecc_step_size=$step; do
            echo "${field#*=}" > "$dir/${field%%=*}"
        done
    done
    echo 130023424 > "$mtdroot/mtd2/size"
    for field in bad_blocks ecc_failures; do echo 0 > "$mtdroot/mtd1/$field"; done
    for partition in ubi-install ubi; do
        echo "$partition" > "$mtdroot/mtd2/name"
        CI_UBIPART=ubi
        sh "$tmp/check"
        platform_check_image "$img"
        [[ $(platform_do_upgrade "$img") == ok ]]
    done
    for field in bad_blocks ecc_failures; do
        echo 1 > "$mtdroot/mtd1/$field"
        reject
        if sh "$tmp/check" 2>/dev/null; then exit 82; fi
        echo 0 > "$mtdroot/mtd1/$field"
    done
    if readback=/dev/null platform_do_upgrade "$img"; then exit 83; fi
    ( fwtool() { echo '{}'; }; reject )
    echo 4 > "$mtdroot/mtd0/ecc_strength"
    reject
    if sh "$tmp/check" 2>/dev/null; then exit 84; fi
done
board=mikrotik,routerboard-493g
[[ $(platform_do_upgrade "$img") == ok ]]
echo 'Passed NAND rejection before write, installer, persistent upgrade, missing partition, kernel failure and RB493G compatibility'
