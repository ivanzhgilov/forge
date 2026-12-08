prepare_initramfs() {
    rdinit=
    kernel=$(sh scripts/support/find-kernel.sh)
    if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then
        printf '%s\n' 'Missing required command: qemu-system-x86_64' >&2
        return 2
    fi
    package=${INITRAMFS_PACKAGE:-initramfs}
    output=$("$@" build "$package")
    archive=$output/boot/initramfs.cpio.gz
    if [ ! -f "$archive" ] || [ ! -r "$archive" ]; then
        printf 'Missing initramfs archive: %s\n' "$archive" >&2
        return 1
    fi
}

# Replace the subprocess so signals reach QEMU or its timeout wrapper.
exec_qemu() {
    serial=$1
    shift
    exec "$@" qemu-system-x86_64 -accel tcg -cpu max -m 256M -display none \
        -nic none -no-reboot -kernel "$kernel" -initrd "$archive" \
        -append "console=ttyS0${rdinit:+ rdinit=$rdinit}" -monitor none -serial "$serial"
}
