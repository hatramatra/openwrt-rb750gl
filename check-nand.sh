#!/bin/sh
set -eu
test "$(cat /tmp/sysinfo/board_name)" = mikrotik,routerboard-750gl || { echo "Wrong board" >&2; exit 74; }
# The driver checks the chip ID before registering partitions. Require
# matching geometry on every partition and a protected bootloader.
rb750gl_partition() {
	local dir="/sys/class/mtd/mtd$1"
	local field value

	shift
	for field in "$@" type=nand; do
		read -r value < "$dir/${field%%=*}" || return 1
		[ "$value" = "${field#*=}" ] || return 1
	done
}

rb750gl_layout() {
	local root

	[ -d /sys/bus/platform/drivers/ams-delta-nand/nand/mtd/mtd0 ] &&
		read -r root < /sys/class/mtd/mtd2/name &&
		{ [ "$root" = ubi-install ] || [ "$root" = ubi ]; } &&
		[ ! -e /sys/class/mtd/mtd3 ] &&
		rb750gl_partition 0 name=booter offset=0 size=262144 flags=0x0 "$@" &&
		rb750gl_partition 1 name=kernel offset=262144 size=3932160 flags=0x400 "$@" &&
		rb750gl_partition 2 name="$root" offset=4194304 flags=0x400 "$@"
}

rb750gl_check_nand() {
	local size marker

	if [ -r /sys/class/mtd/mtd2/size ] && read -r size < /sys/class/mtd/mtd2/size; then
		case "$size" in
		62914560)
			rb750gl_layout erasesize=16384 writesize=512 oobsize=16 \
				ecc_strength=1 ecc_step_size=256 && return 0
			;;
		130023424)
			if rb750gl_layout erasesize=131072 writesize=2048 oobsize=64 \
				ecc_strength=8 ecc_step_size=512; then
				marker=rb750gl_benand
			elif rb750gl_layout erasesize=131072 writesize=2048 oobsize=64 \
				ecc_strength=1 ecc_step_size=256; then
				marker=rb750gl_toshiba_raw
			else
				echo "RB750GL: unsupported Toshiba geometry or ECC. Refusing upgrade." >&2
				return 74
			fi
			rb750gl_partition 1 bad_blocks=0 ecc_failures=0 &&
				return 0
			echo "RB750GL: check kernel blocks and ECC failures ($marker). Refusing upgrade." >&2
			return 74
			;;
		esac
	fi

	echo "RB750GL: unsupported, missing or read-only NAND layout. Check dmesg for the full NAND ID. Refusing upgrade." >&2
	return 74
}

rb750gl_check_nand
echo "RB750GL NAND driver and partition layout verified."
