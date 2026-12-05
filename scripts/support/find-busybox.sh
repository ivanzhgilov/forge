#!/bin/sh
set -eu

busybox=${INITRAMFS_BUSYBOX:-$(command -v busybox || :)}
if [ ! -f "$busybox" ] || [ ! -r "$busybox" ]; then
    printf '%s\n' 'Set INITRAMFS_BUSYBOX to a readable static x86_64 BusyBox binary.' >&2
    exit 2
fi
printf '%s\n' "$busybox"
