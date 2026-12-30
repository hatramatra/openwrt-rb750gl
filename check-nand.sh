#!/bin/sh
set -eu
test "$(cat /tmp/sysinfo/board_name)" = mikrotik,routerboard-750gl || { echo "Wrong board" >&2; exit 74; }
# The RB750GL driver registers MTD only after checking Samsung ec:76,
# the small-page geometry, the bad block table and the Hamming self-test.
rb750gl_partition() {
	local dir="/sys/class/mtd/mtd$1"
	local field value

	shift
	for field in "$@" type=nand erasesize=16384 writesize=512 oobsize=16 \
		ecc_strength=1 ecc_step_size=256; do
		read -r value < "$dir/${field%%=*}" || return 1
		[ "$value" = "${field#*=}" ] || return 1
	done
}

rb750gl_check_nand() {
	local root

	[ -d /sys/bus/platform/drivers/ams-delta-nand/nand/mtd/mtd0 ] &&
		read -r root < /sys/class/mtd/mtd2/name &&
		{ [ "$root" = ubi-install ] || [ "$root" = ubi ]; } &&
		[ ! -e /sys/class/mtd/mtd3 ] &&
		rb750gl_partition 0 name=booter offset=0 size=262144 flags=0x0 &&
		rb750gl_partition 1 name=kernel offset=262144 size=3932160 flags=0x400 &&
		rb750gl_partition 2 name="$root" offset=4194304 size=62914560 flags=0x400 &&
		return 0

	echo "RB750GL: unsupported or missing NAND. Expected Samsung ec:76, 64 MiB, 512+16 pages and the protected RouterBOOT layout. Refusing upgrade." >&2
	# validate_firmware_image treats 74 as non-forceable.
	return 74
}

rb750gl_check_nand
echo "RB750GL NAND driver and partition layout verified."
