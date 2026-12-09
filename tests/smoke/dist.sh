#!/bin/sh
set -eu

version=$(cat src/forge/VERSION)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM

(cd dist && sha256sum -c SHA256SUMS)
tar -xzf "dist/forge-$version-linux-x86_64.tar.gz" -C "$work"
cd "$work"
release="$PWD/forge-$version"
export PREFIX="$PWD/install"
"$release/install.sh"
"$release/install.sh"

forge="$PREFIX/bin/forge"
test "$("$forge" --version)" = "Forge $version"
cmp "$release/share/bash-completion/completions/forge" "$PREFIX/share/bash-completion/completions/forge"
"$forge" build hello --project "$release"
profile=$("$forge" profile hello --project "$release")
test "$("$profile/bin/hello")" = 'Hello from Forge!'
echo 'Forge release archive passed'
