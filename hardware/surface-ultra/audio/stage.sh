#!/usr/bin/env bash
# Prepare independent, checksum-verified makepkg source directories. Never install.
set -euo pipefail
if (( $# != 2 )); then
  echo "usage: $0 PATCHED_LINUX_TREE NEW_OUTPUT_DIRECTORY" >&2
  exit 2
fi
root=$(dirname "$(realpath "$0")")
tree=$(realpath -e "$1")
mkdir -- "$2"
out=$(realpath "$2")
for recipe in soundwire rt1320 rt721; do
  (
    mkdir "$out/$recipe"
    cd "$out/$recipe"
    cp "$root/$recipe/PKGBUILD" .
    source=() sha256sums=()
    # shellcheck disable=SC1091
    source ./PKGBUILD
    [[ ${#source[@]} == "${#sha256sums[@]}" ]]
    for i in "${!source[@]}"; do
      file=${source[i]}
      case "$file" in
        bus.h) from="$tree/drivers/soundwire" ;;
        Makefile|mt8901-*|mtk-sdw*) from="$tree/drivers/soundwire/mediatek" ;;
        rt*.[ch]) from="$tree/sound/soc/codecs" ;;
        *) from="$root/$recipe" ;;
      esac
      cp "$from/$file" .
      printf '%s  %s\n' "${sha256sums[i]}" "$file" | sha256sum -c --strict -
    done
  )
done
