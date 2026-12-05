prepare_initramfs() {
    rdinit=
    kernel=$(sh scripts/support/find-kernel.sh)
    busybox=$(sh scripts/support/find-busybox.sh)
    for command in qemu-system-x86_64 cpio gzip readelf; do
        if ! command -v "$command" >/dev/null 2>&1; then
            printf 'Missing required command: %s\n' "$command" >&2
            return 2
        fi
    done
    archive=$work/initramfs.cpio.gz
    set -- "$@" initramfs --busybox "$busybox" --output "$archive"
    while IFS= read -r profile; do
        [ -z "$profile" ] || set -- "$@" --profile "$profile"
    done <<EOF
${INITRAMFS_PROFILES:-}
EOF
    "$@"
}

# Replace the subprocess so signals reach QEMU or its timeout wrapper.
exec_qemu() {
    serial=$1
    shift
    exec "$@" qemu-system-x86_64 -accel tcg -cpu max -m 256M -display none \
        -nic none -no-reboot -kernel "$kernel" -initrd "$archive" \
        -append "console=ttyS0${rdinit:+ rdinit=$rdinit}" -monitor none -serial "$serial"
}
