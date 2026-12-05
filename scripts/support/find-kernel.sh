#!/bin/sh
set -eu

find_arch_kernel() {
    command -v pacman >/dev/null 2>&1 || return 0
    pacman -Qlq linux 2>/dev/null |
        while IFS= read -r candidate; do
            case $candidate in
                */vmlinuz)
                    if [ -f "$candidate" ] && [ -r "$candidate" ]; then
                        printf '%s\n' "$candidate"
                        break
                    fi
                    ;;
            esac
        done
}

kernel=${INITRAMFS_KERNEL:-$(find_arch_kernel)}
if [ ! -f "$kernel" ] || [ ! -r "$kernel" ]; then
    printf '%s\n' 'Set INITRAMFS_KERNEL to a readable x86_64 Linux kernel image.' >&2
    exit 2
fi
printf '%s\n' "$kernel"
