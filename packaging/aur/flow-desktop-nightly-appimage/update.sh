#!/usr/bin/env bash
# Update PKGBUILD (and .SRCINFO when makepkg is available) to the latest
# Flow-Tube/Flow-Desktop nightly AppImage release from SHA256SUMS.
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pkgbuild="$dir/PKGBUILD"
sums_url="https://github.com/Flow-Tube/Flow-Desktop/releases/download/nightly/SHA256SUMS"

sums="$(curl -fsSL "$sums_url")"

x64_line="$(awk '$2 ~ /^Flow-Nightly_.*_linux-x64\.AppImage$/ { print; exit }' <<<"$sums")"
arm64_line="$(awk '$2 ~ /^Flow-Nightly_.*_linux-arm64\.AppImage$/ { print; exit }' <<<"$sums")"

if [[ -z $x64_line || -z $arm64_line ]]; then
  echo "error: could not find both linux-x64 and linux-arm64 AppImage entries in SHA256SUMS" >&2
  exit 1
fi

read -r x64_sum x64_file <<<"$x64_line"
read -r arm64_sum arm64_file <<<"$arm64_line"

x64_ver="${x64_file#Flow-Nightly_}"
x64_ver="${x64_ver%_linux-x64.AppImage}"
arm64_ver="${arm64_file#Flow-Nightly_}"
arm64_ver="${arm64_ver%_linux-arm64.AppImage}"

if [[ $x64_ver != "$arm64_ver" ]]; then
  echo "error: version mismatch between x64 ($x64_ver) and arm64 ($arm64_ver)" >&2
  exit 1
fi

pkgver="${x64_ver//-nightly/nightly}"
if [[ ! $pkgver =~ ^[0-9]+(\.[0-9]+)*nightly\.[0-9]+$ ]]; then
  echo "error: unexpected nightly version '$x64_ver' (mapped to '$pkgver')" >&2
  exit 1
fi

sed -i \
  -e "s/^pkgver=.*/pkgver=$pkgver/" \
  -e "s/^pkgrel=.*/pkgrel=1/" \
  -e "s/^sha256sums_x86_64=.*/sha256sums_x86_64=('$x64_sum')/" \
  -e "s/^sha256sums_aarch64=.*/sha256sums_aarch64=('$arm64_sum')/" \
  "$pkgbuild"

echo "Updated PKGBUILD to $pkgver"
echo "  x86_64:  $x64_sum  $x64_file"
echo "  aarch64: $arm64_sum  $arm64_file"

if command -v makepkg >/dev/null 2>&1 && [[ $EUID -ne 0 ]]; then
  (cd "$dir" && makepkg --printsrcinfo > .SRCINFO)
  echo "Regenerated .SRCINFO"
else
  echo "Note: run 'makepkg --printsrcinfo > .SRCINFO' as a non-root user on Arch to regenerate .SRCINFO."
fi
