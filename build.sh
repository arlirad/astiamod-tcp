#!/bin/sh
# Build tcp.km against an Astia kernel source tree.
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
kernel=${ASTIA_KERNEL_SOURCE_DIR:-$root/../astiakrn}
cxx=${CXX:-clang++}
ld=${LD:-ld.lld}
out=${TCP_BUILD:-$root/build}
arch=${ASTIA_ARCH:-x86_64}

if [ "$arch" != x86_64 ]; then
    echo "tcp: only the x86_64 module ABI is mapped so far (got '$arch')" >&2
    exit 1
fi

if [ ! -f "$kernel/include/astia/module.hpp" ]; then
    echo "Astia kernel source missing public module headers: $kernel" >&2
    exit 1
fi

if ! command -v "$ld" >/dev/null 2>&1; then
    echo "linker not found: $ld" >&2
    exit 1
fi

mkdir -p "$out/obj"
objects=
for source in tcp.cpp socket.cpp socketer.cpp proto/tcp.cpp; do
    object=$out/obj/$(printf '%s' "$source" | sed 's#/#_#g; s#\.cpp$##').o
    "$cxx" -std=c++20 -O2 \
        -ffreestanding -fno-builtin -fno-pic -fno-pie \
        -fno-exceptions -fno-rtti -fno-threadsafe-statics \
        -fno-stack-protector -fno-omit-frame-pointer \
        -mno-red-zone -mcmodel=large -mno-sse -mno-mmx -mgeneral-regs-only \
        -fno-asynchronous-unwind-tables -fno-use-cxa-atexit \
        -DASTIA_MODULE_ET_REL=1 -Wall -Wextra -Werror -pedantic \
        -fno-sanitize=all \
        -I"$kernel/include" -I"$kernel/include/arch/$arch" \
        -I"$root/tcp" \
        -c "$root/tcp/$source" -o "$object"
    objects="$objects $object"
done

# shellcheck disable=SC2086
"$ld" -r $objects -o "$out/tcp.km"

echo "built tcp module: $out/tcp.km"
