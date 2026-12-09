#!/bin/sh
set -eu

export PATH=/profile/bin:/usr/local/bin:/bin:/usr/bin
if [ -d /proc ] && [ ! -r /proc/self/exe ]; then
    /bin/busybox mount -t proc proc /proc || exit 1
fi
test "$(command -v hello)" = /profile/bin/hello
test "$(command -v dictionary)" = /profile/bin/dictionary
test "$(command -v greeting)" = /profile/bin/greeting

test "$(command -v forge)" = /profile/bin/forge
version=$(forge --version)
case "$version" in
    "Forge "[0-9]*) ;;
    *) exit 1 ;;
esac
forge --help

greeting=$(hello)
test "$greeting" = 'Hello from Forge!'
value=$(printf '%s\n' 'alpha entry' | dictionary)
test "$value" = 'description of alpha entry'
test -r /profile/libexec/greeting/resources/message.txt
message=$(greeting)
test "$message" = 'Hello from a runtime dependency!'
cd /root/forge-demo
test ! -e store
output=$(forge build greeting)
test -x "$output/bin/greeting"
profile=$(forge profile greeting)
test "$("$profile/bin/greeting")" = 'Hello from a runtime dependency!'
test "$(forge build greeting)" = "$output"
echo 'Forge profile programs passed'
exec /bin/busybox poweroff -f
