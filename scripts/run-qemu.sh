#!/bin/sh
set -eu
. ./scripts/support/qemu.sh

prepare_initramfs "$@"
exec_qemu mon:stdio
