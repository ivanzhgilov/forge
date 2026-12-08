#!/bin/sh
set -eu

mkdir -p root/bin root/usr/bin
install -m 755 "$FORGE_BUILD_INPUT_1/bin/busybox" root/bin/busybox
ln -s busybox root/bin/sh
install -m 755 init root/init

if [ "$FORGE_BUILD_INPUT_COUNT" -gt 1 ]; then
    guile --no-auto-compile -s merge-profiles.scm
fi

cd root
find . -print0 > ../entries
LC_ALL=C sort -z ../entries > ../entries.sorted
cpio --null --create --format=newc --owner=0:0 --quiet \
    < ../entries.sorted > ../initramfs.cpio
gzip -n -c ../initramfs.cpio > ../initramfs.cpio.gz
