#!/bin/sh
set -eu

version=$(cat src/forge/VERSION)
name="forge-$version"
case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) archive="$name-linux-x86_64.tar.gz" ;;
    *) echo "Forge release archives require a Linux x86-64 build host." >&2; exit 1 ;;
esac

mkdir -p dist
work=$(mktemp -d "$PWD/dist/.stage.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM
root="$work/$name"

"$1" install DESTDIR="$root" PREFIX=
install -m755 scripts/install.sh "$root/install.sh"
# Include the sources used by the bundled recipes, including Forge itself.
tar --exclude=src/build --exclude=sources/dictionary/build -cf "$work/project.tar" packages sources src docs README.md LICENSE
tar -xf "$work/project.tar" -C "$root"

(
    cd "$work"
    tar -czf "$archive" "$name"
    sha256sum "$archive" > SHA256SUMS
)
mv -f -- "$work/$archive" "dist/$archive"
mv -f -- "$work/SHA256SUMS" dist/SHA256SUMS
