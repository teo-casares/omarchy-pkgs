#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Prepare source only. Use local Git objects and a new output directory.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
recipes=pkgbuilds/linux-omarchy-aarch64
case "${1:-}:$#" in
  combined:5)
    base=0be5e2988aee7485166339c35e7cdebb694704ef
    nv=f6913565e860631c94879f463d0f3e0a7e7da9e2
    src=92e118f37ec9971bb20f91144cc5907fac4af7899f60109681ce2462e0e22eec
    [[ $(sha256sum < "$3" | cut -d' ' -f1) == "$src" ]] || {
      echo "Expected the Linux 7.3.8 tar.xz from kernel.org" >&2
      exit 1
    }
    git -C "$4" cat-file -e "$nv^{commit}"
    ;;
  packages:3)
    base=cb93a1be6e10ecbb345a3a6eda8ec3ef2b0c58e9
    ;;
  *)
    echo "Usage: $0 combined OMARCHY_PKGS LINUX_TAR_XZ NVIDIA_GIT NEW_OUTPUT" >&2
    echo "       $0 packages OMARCHY_PKGS NEW_OUTPUT" >&2
    exit 2
    ;;
esac

git -C "$2" cat-file -e "$base^{commit}"
out=${!#}
mkdir -- "$out"
out=$(realpath -- "$out")
if [[ $1 == packages ]]; then
  git -C "$2" archive "$base" | tar -C "$out" -xf -
  (
    cd "$out"
    patch -s --batch --fuzz=0 --no-backup-if-mismatch -Np1 < "$here/stacked.diff"
    sha256sum -c "$here/packages.sha256"
  )
  echo "Prepared the input and GPU package candidates under $out/pkgbuilds"
  exit 0
fi

mkdir "$out"/{linux,nvidia}
git -C "$2" archive "$base" "$recipes" | tar -C "$out" -xf -
git -C "$4" archive "$nv" | tar -C "$out/nvidia" -xf -
tar -C "$out/linux" --strip-components=1 -xf "$3"
cd "$out"
# Read only local patch names, in source array order. Never source PKGBUILD.
awk '/^source=\(/{on=1; next} /^\)/{on=0}
     {sub(/\{,\.sig\}$/, "", $1)}
     on && NF==1 && $1~/\.patch$/ {print $1}' "$recipes/PKGBUILD" > series
[[ $(grep -c '^nvidia-' series) == 8 && $(wc -l < series) == 750 ]]
apply() {
  patch -s --batch --fuzz=0 --no-backup-if-mismatch -d "$1" -Np1 < "$2"
}
while read -r file; do
  case "$file" in
    nvidia-*) apply nvidia "$recipes/$file" ;;
    *) apply linux "$recipes/$file" ;;
  esac
done < series

# Mirror the reproducible builder identity used by Omarchy.
sed -i -e 's/^  HOSTNAME.*/  HOSTNAME = echo archlinux/' \
       -e 's/^WHOAMI.*/WHOAMI = echo archlinux-builder/' \
       -e 's/^DATE.*/DATE = date -r version.mk/' nvidia/utils.mk
for name in serial acpi hid; do
  apply linux "$here/combined/$name.patch"
done
apply nvidia "$here/combined/nvidia.patch"
sha256sum -c "$here/combined/sources.sha256"
echo "Prepared the 7.3.8-11 compatibility sources under $out/linux and $out/nvidia"
