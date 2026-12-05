#!/bin/sh
set -eu
. ./scripts/support/qemu.sh

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
prepare_initramfs "$@"
(exec_qemu mon:stdio)
