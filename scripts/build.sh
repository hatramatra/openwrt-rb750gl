#!/bin/bash
# Build from a fresh release tree. Keep local credentials outside this checkout.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ ! -e openwrt ]] || { echo "Expected a fresh openwrt/ directory" >&2; exit 1; }
git clone --branch v25.12.7 --depth=1 https://github.com/openwrt/openwrt.git openwrt
cd openwrt
test "$(git rev-parse HEAD)" = 9b2171e9c4934faed2e074f9075c26686b55b505
git apply ../rb750gl.patch
cp ../feeds.conf .
./scripts/feeds update packages luci
./scripts/feeds install luci-ssl luci-proto-wireguard jool-tools-netfilter
cp ../build.config .config
make defconfig
install -Dm644 ../distfeeds.list files/etc/apk/repositories.d/distfeeds.list
install -Dm644 ../rb750gl-release files/etc/rb750gl-release
# Use a fresh APK key for local rebuilds. Release maintainers supply the
# matching signing key via an external path. Never put it in the public tree.
if [[ -n ${APK_SIGNING_KEY:-} ]]; then
    install -m600 "$APK_SIGNING_KEY" private-key.pem
    openssl ec -in private-key.pem -pubout -out public-key.pem
    cmp public-key.pem ../public-key.pem
else
    (umask 077; openssl ecparam -name prime256v1 -genkey -noout -out private-key.pem)
    openssl ec -in private-key.pem -pubout -out public-key.pem
    # A local build has its own trust root. Do not mix in the published feed.
    sed -i '/hatramatra.github.io/d' files/etc/apk/repositories.d/distfeeds.list
fi
FAKEROOTDONTTRYCHOWN=1 make -j"${JOBS:-2}"
