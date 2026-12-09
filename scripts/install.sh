#!/bin/sh
set -eu

prefix=${PREFIX:-"$HOME/.local"}
case "$prefix" in
    /*) ;;
    *) prefix="$PWD/$prefix" ;;
esac
CDPATH= cd -- "$(dirname -- "$0")"

version=$(cat lib/forge/forge/VERSION)
actual=$(bin/forge --version)
if [ "$actual" != "Forge $version" ]; then
    echo "Expected Forge $version, got $actual" >&2
    exit 1
fi

mkdir -p -- "$prefix/lib/forge"
cp -R -- lib/forge/. "$prefix/lib/forge/"
install -Dm644 share/bash-completion/completions/forge "$prefix/share/bash-completion/completions/forge"
install -Dm755 bin/forge "$prefix/bin/forge"
printf 'Installed Forge %s in %s\n' "$version" "$prefix"
