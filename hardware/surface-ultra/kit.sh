#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Work in a new output directory, never in /boot or the running module tree.
set -euo pipefail
kit=$(dirname "$(realpath "$0")")
repo=$(realpath "$kit/../..")
recipes=(surface-ultra-platform-dkms surface-ultra-sensors-dkms surface-ultra-camera-dkms)
usage() {
  cat <<'EOF'
Microsoft Surface Laptop Ultra (2115, ARM64) • 7.3.8-11-omarchy • NVIDIA 620.85.02
  ./kit.sh verify
  ./kit.sh stage OMARCHY_PKGS_GIT LINUX_7_3_8_TAR_XZ NVIDIA_GIT NEW_DIRECTORY
  ./kit.sh doctor
verify checks the published source bundle. stage prepares sources and six
package directories. doctor checks an existing desktop as the logged-in user.
None installs drivers, edits the boot menu or records audio or video.
EOF
}
verify() {
  (cd "$repo"; sha256sum --strict --quiet -c hardware/surface-ultra/SHA256SUMS)
  echo "Surface kit checksums passed"
}
case "${1:-help}:$#" in
  help:0|help:1|--help:1|-h:1) usage ;;
  verify:1) verify ;;
  doctor:1) exec "$repo/pkgbuilds/surface-ultra-platform-dkms/surface-ultra-check" ;;
  stage:5)
    if (( EUID == 0 )); then echo "Stage as an ordinary user." >&2; exit 2; fi
    verify
    mkdir -- "$5"
    out=$(realpath "$5")
    "$kit/kernel/prepare.sh" combined "$2" "$3" "$4" "$out/combined"
    "$kit/audio/stage.sh" "$out/combined/linux" "$out/audio"
    mkdir "$out/packages"
    for name in "${recipes[@]}"; do
      cp -R "$repo/pkgbuilds/$name" "$out/packages/"
    done
    printf '%s\n' packages/surface-ultra-{platform,sensors,camera}-dkms audio/{soundwire,rt1320,rt721} >"$out/build-order"
    echo "Staged in $out. Follow the README before building or installing."
    ;;
  *) usage >&2; exit 2 ;;
esac
