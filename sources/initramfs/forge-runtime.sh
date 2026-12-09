#!/bin/sh
set -eu

# The launcher uses /proc/self/exe to locate its compiled Forge modules.
mkdir -p root/proc root/tmp
chmod 1777 root/tmp
libdir=$(pkg-config --variable=libdir guile-3.0)
datadir=$(pkg-config --variable=prefix guile-3.0)/share
test -n "$libdir" || exit 1
for dir in "$datadir/guile/3.0" "$libdir/guile/3.0/ccache" "$libdir/gconv"; do
    test -d "$dir"
    mkdir -p "root$dir"
    cp -RL "$dir/." "root$dir/"
done

# Keep Forge's coreutils ahead of BusyBox applets in the guest PATH.
# Follow symlinks to copy the executable selected on the build host.
mkdir -p root/usr/local/bin
for tool in cp install mkdir mv rm sha256sum; do
    install -m 755 "$(command -v "$tool")" "root/usr/local/bin/$tool"
done

for binary in root/profile/bin/forge root/usr/local/bin/*; do
    LC_ALL=C ldd "$binary" > forge.ldd
    if grep -q 'not found' forge.ldd; then
        cat forge.ldd >&2
        exit 1
    fi
    awk '$2 == "=>" && $3 ~ /^\// { print $3 }
         $1 ~ /^\// { print $1 }' forge.ldd
done > forge.libs
test -s forge.libs
sort -u forge.libs > forge.libs.sorted
while IFS= read -r lib; do
    install -D -m 755 "$lib" "root$lib"
done < forge.libs.sorted
