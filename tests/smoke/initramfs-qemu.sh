#!/bin/sh
set -eu
. ./scripts/support/qemu.sh

boot_timeout=${INITRAMFS_QEMU_TIMEOUT:-60}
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
if ! command -v timeout >/dev/null 2>&1; then
    printf '%s\n' 'Missing required command: timeout' >&2
    exit 2
fi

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

prepare_initramfs "$@"
log=$work/qemu.log
exec_qemu stdio timeout --kill-after=5s "$boot_timeout" </dev/null >"$log" 2>&1 &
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
