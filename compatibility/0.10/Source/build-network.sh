#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 6 ]]; then
    echo "Usage: bash build-network.sh CLANG LD64 EXTRACTED_SDK PUREDARWIN NETWORK_CMDS OUTPUT" >&2
    exit 2
fi
clang=$(command -v "$1")
linker=$(command -v "$2")
sdk=$(realpath "$3")
pure=$(realpath "$4")
network=$(realpath "$5")
output=$(realpath -m "$6")
source=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
mkdir -p "$output"
objects=$(mktemp -d)
trap 'rm -rf "$objects"' EXIT

resources=$("$clang" -print-resource-dir)
cc=("$clang" -target x86_64-apple-macos26.5 -O2 -fno-builtin -fno-stack-protector -nostdinc
    -DPRIVATE=1 -D__DARWIN_ONLY_UNIX_CONFORMANCE=1 -isystem "$resources/include" -isystem "$sdk/include"
    -I "$pure/src/Libraries/libresolv/include" -idirafter "$pure/src/Kernel/xnu/bsd")
link=("$linker" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$sdk")

compile() {
    local object=$1 file=$2
    shift 2
    "${cc[@]}" "$@" -c "$file" -o "$objects/$object.o"
}
build_tool() {
    local name=$1
    shift
    "${link[@]}" "$@" "$sdk/libSystem.B.dylib" -o "$output/$name"
}

shared="$network/network_cmds_lib"
compile network-cmds-lib "$shared/network_cmds_lib.c"
compile gmt2local "$shared/gmt2local.c"
for name in ping arp route; do
    compile "$name" "$network/$name.tproj/$name.c" -I "$shared"
done
libc="$pure/src/Libraries/libSystem/libc"
for name in inet_network inet_lnaof inet_netof inet_makeaddr linkaddr; do
    compile "$name" "$libc/net/FreeBSD/$name.c" -I "$libc/fbsdcompat"
done
build_tool ping "$objects/ping.o" "$objects/network-cmds-lib.o" "$objects/gmt2local.o"
build_tool arp "$objects/arp.o" "$objects/network-cmds-lib.o"
build_tool route "$objects/route.o" "$objects/network-cmds-lib.o" \
    "$objects/inet_network.o" "$objects/inet_lnaof.o" "$objects/linkaddr.o"

netstat="$pure/src/Userspace/netstat"
sed 's/pr_reinit(params, tp->pr_name, tp->pr_protocol,/pr_reinit(params, tp->pr_protocol, tp->pr_name,/' \
    "$netstat/main.c" >"$objects/netstat-main.c"
netstat_objects=()
for name in bpf data if inet inet6 ipsec main mbuf mcast misc mptcp route systm tp_astring unix vsock network_cmds_lib; do
    file="$netstat/$name.c"
    if [[ "$name" == main ]]; then file="$objects/netstat-main.c"; fi
    compile "netstat-$name" "$file" -I "$netstat" -I "$netstat/shim" -DINET6 -DIPSEC -DUSE_RFC2292BIS=1 \
        -D__APPLE_USE_RFC_3542=1 -D__APPLE_API_OBSOLETE=1
    netstat_objects+=("$objects/netstat-$name.o")
done
build_tool netstat "${netstat_objects[@]}" "$objects/inet_lnaof.o" "$objects/inet_netof.o"

ifconfig="$network/ifconfig.tproj"
cp "$ifconfig/ifconfig.c" "$objects/ifconfig.c"
patch --batch "$objects/ifconfig.c" "$source/ifconfig.patch"
ifconfig_objects=()
for file in "$ifconfig"/*.c; do
    name=$(basename "$file" .c)
    if [[ "$name" == ifconfig ]]; then file="$objects/ifconfig.c"; fi
    compile "ifconfig-$name" "$file" -I "$ifconfig" -I "$shared" -DINET6
    ifconfig_objects+=("$objects/ifconfig-$name.o")
done
build_tool ifconfig "${ifconfig_objects[@]}" "$objects/network-cmds-lib.o" "$objects/linkaddr.o" "$objects/inet_makeaddr.o"
