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
expected='Forge initramfs ready'
if [ "$package" = initramfs-demo ]; then
    expected='Forge profile programs passed'
    rdinit=/forge-profile-test
    cp tests/smoke/profile-programs.sh "$work/forge-profile-test"
    chmod 755 "$work/forge-profile-test"
    (cd "$work" && printf '%s\n' forge-profile-test | cpio -o -H newc --owner=0:0 --quiet > test.cpio)
    cat "$archive" > "$work/initramfs.cpio.gz"
    archive=$work/initramfs.cpio.gz
    gzip -nc "$work/test.cpio" >> "$archive"
fi

exec_qemu stdio timeout --kill-after=5s "$boot_timeout" </dev/null >"$log" 2>&1 &
qemu_pid=$!
while kill -0 "$qemu_pid" 2>/dev/null; do
    if grep -Fq "$expected" "$log"; then
        printf '%s\n' "$expected"
        exit 0
    fi
    sleep 0.1
done

status=0
wait "$qemu_pid" || status=$?
qemu_pid=
if grep -Fq "$expected" "$log"; then
    printf '%s\n' "$expected"
    exit 0
fi
case $status in
    124|137) printf 'Timed out after %s seconds waiting for "%s".\n' "$boot_timeout" "$expected" >&2 ;;
    *) printf 'QEMU exited while waiting for "%s" (status %s).\n' "$expected" "$status" >&2 ;;
esac
cat "$log" >&2
exit 1
