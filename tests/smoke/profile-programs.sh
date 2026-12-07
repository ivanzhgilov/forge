#!/bin/sh
set -eu

export PATH=/profile/bin:/bin:/usr/bin
test "$(command -v hello)" = /profile/bin/hello
test "$(command -v dictionary)" = /profile/bin/dictionary
test "$(command -v greeting)" = /profile/bin/greeting

greeting=$(hello)
test "$greeting" = 'Hello from Forge!'
value=$(printf '%s\n' 'alpha entry' | dictionary)
test "$value" = 'description of alpha entry'
test -r /profile/libexec/greeting/resources/message.txt
message=$(greeting)
test "$message" = 'Hello from a runtime dependency!'
echo 'Forge profile programs passed'
exec /bin/busybox poweroff -f
