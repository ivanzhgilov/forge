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
busybox=${INITRAMFS_BUSYBOX:-$(command -v busybox || :)}
boot_timeout=$INITRAMFS_QEMU_TIMEOUT

if [ ! -f "$kernel" ] || [ ! -r "$kernel" ]; then
    printf '%s\n' 'Set INITRAMFS_KERNEL to a readable x86_64 Linux kernel image.' >&2
    exit 2
fi
if [ ! -f "$busybox" ] || [ ! -r "$busybox" ]; then
    printf '%s\n' 'Set INITRAMFS_BUSYBOX to a readable static x86_64 BusyBox binary.' >&2
    exit 2
fi
case $boot_timeout in
    ''|*[!0-9]*)
        printf '%s\n' 'INITRAMFS_QEMU_TIMEOUT must be a positive number of seconds.' >&2
        exit 2
        ;;
esac
if ! [ "$boot_timeout" -gt 0 ] 2>/dev/null; then
    printf '%s\n' 'INITRAMFS_QEMU_TIMEOUT must be a positive number of seconds.' >&2
    exit 2
fi
for command in qemu-system-x86_64 timeout cpio gzip readelf; do
    if ! command -v "$command" >/dev/null 2>&1; then
        printf 'Missing required command: %s\n' "$command" >&2
        exit 2
    fi
done

work=$(mktemp -d)
qemu_pid=
cleanup() {
    if [ -n "$qemu_pid" ]; then
        kill "$qemu_pid" 2>/dev/null || :
        wait "$qemu_pid" 2>/dev/null || :
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

archive=$work/initramfs.cpio.gz
log=$work/qemu.log
"$@" -c '
(use-modules (forge initramfs) (ice-9 match))
(match (cdr (command-line))
  ((busybox tree archive)
   (pack-initramfs (stage-initramfs busybox tree) archive)))
' "$busybox" "$work/tree" "$archive"

timeout --kill-after=5s "$boot_timeout" qemu-system-x86_64 \
    -accel tcg -cpu max -m 256M -display none -monitor none -serial stdio \
    -nic none -no-reboot -kernel "$kernel" -initrd "$archive" \
    -append 'console=ttyS0' </dev/null >"$log" 2>&1 &
qemu_pid=$!

while kill -0 "$qemu_pid" 2>/dev/null; do
    if grep -Fq 'Forge initramfs ready' "$log"; then
        printf '%s\n' 'Forge initramfs ready'
        exit 0
    fi
    sleep 0.1
done

status=0
wait "$qemu_pid" || status=$?
qemu_pid=
if grep -Fq 'Forge initramfs ready' "$log"; then
    printf '%s\n' 'Forge initramfs ready'
    exit 0
fi
case $status in
    124|137) printf 'QEMU did not reach /init within %s seconds.\n' "$boot_timeout" >&2 ;;
    *) printf 'QEMU exited before /init reported readiness (status %s).\n' "$status" >&2 ;;
esac
cat "$log" >&2
exit 1
