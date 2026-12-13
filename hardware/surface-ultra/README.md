# Microsoft Surface Laptop Ultra on Omarchy

This kit brings up the **ARM64 Surface Laptop Ultra 2115 with NVIDIA N1X**. It ties the changes to one hardware run on December 12, 2026, using `7.3.8-11-omarchy` and NVIDIA `620.85.02`. It does not target Snapdragon Surface models.

**Start with a working installation and recovery entry.** The kit prepares sources for review and packaging. You still build the matching kernel, NVIDIA modules and boot image. A clean installation from this checkout has not been demonstrated. No script installs packages, changes the active boot menu or enables authentication on your behalf.

## Prepare everything together

From the repository root, run these steps as an ordinary user. Use Bash, Git, GNU coreutils, tar, xz, patch, awk and curl. Allow several GiB for the kernel sources and builds.

```bash
cd hardware/surface-ultra
./kit.sh verify
work=$(mktemp -d)
git clone --no-checkout https://github.com/omacom/omarchy-pkgs.git "$work/pkgs"
git clone --no-checkout --depth 1 --branch 620.85.02 \
  https://github.com/NVIDIA/open-gpu-kernel-modules.git "$work/nv"
curl -fL https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.8.tar.xz \
  -o "$work/linux-7.3.8.tar.xz"
./kit.sh stage "$work/pkgs" "$work/linux-7.3.8.tar.xz" "$work/nv" "$work/surface"
```

Staging reads pinned Git commits and checks the Linux archive, four patched source files and 36 audio inputs. It requires a new output directory. Use a fresh directory if a step fails. The output has the patched Linux and NVIDIA sources under `combined/`, six package recipes and a `build-order` file. Keep the matching Omarchy kernel configuration and headers. Do not mix modules between kernels just because their release names match.

After reviewing the [kernel build notes](kernel/README.md), use an ARM64 Arch build environment with `base-devel`, matching headers, DKMS and the dependencies in each recipe. With the matching release running, the following builds the six packages without installing them. The camera and sensor recipes fetch pinned Git sources. The first unmet dependency or checksum failure stops the build.

```bash
(
  set -e
  cd "$work/surface"
  while IFS= read -r dir; do
    (cd "$dir" && makepkg --cleanbuild --check)
  done < build-order
)
```

## How the pieces fit

| Step | Component | What depends on it |
| --- | --- | --- |
| 1 | [Kernel and NVIDIA](kernel/README.md) | ACPI exposes the controllers, HID handles the pressure pad, the serial fallback avoids a baud warning and NVIDIA avoids early power faults. Build all matching modules together. |
| 2 | [Platform DKMS](../../pkgbuilds/surface-ultra-platform-dkms/PKGBUILD) and [load order](platform/README.md) | The GPU needs its memory map first. The Surface controller needs the UART clock helper before the battery, fan and profiles can work. |
| 3 | [Sensors](../../pkgbuilds/surface-ultra-sensors-dkms/README.package.md) and [cameras](../../pkgbuilds/surface-ultra-camera-dkms/README.package.md) | The button and light sensor feed power and brightness policy. Obtain signed camera firmware from your own Windows installation. RGB and IR share one path. |
| 4 | [Audio](audio/README.md) | The bus driver and pad settings expose the internal card. The two codec fixes handle early mixer restores and stereo microphone use during playback. Keep an existing working DKMS host in place of the optional SoundWire package. |
| 5 | [Boot and rollback](boot/README.md) | Keep a separate working entry. Stage the matching early input, storage and GPU modules together before restarting. Root filesystem overrides affect every entry on the same release. |
| 6 | [Optional IR lock reference](face-unlock/README.md) | The prototype needs the IR driver and an independent password path. The kit includes no credential, template, model or PAM service. Spoof resistance is unknown. |

**Upgrading from the earlier camera trial** — Check for `surface-ultra-camera-trial-7311` with pacman. Its depmod priority rule can shadow the new DKMS build. Make sure the replacement builds for the target kernel, retire the old trial with pacman, run `sudo sh -c 'umask 022 && depmod -a 7.3.8-11-omarchy'` and verify `modinfo -n surface_ultra_cam` selects the DKMS path. Never unload the running CCU or camera driver. Use the next planned reboot.

Camera conflicts with the Surface Laptop 7 support and Laptop 8 camera tuning packages reflect shared tuning paths. If either is installed, confirm the hardware before proceeding. Do not replace them on a different model.

## What ran on the laptop

All 28 desktop checks passed on the combined image. The built-in keyboard unlocked the disk and the touchpad moved, clicked and scrolled. Three GPU workload rounds completed without translation faults or Xids. The revised audio drivers let a stereo microphone stream and muted playback advance together without bus clashes. Wired headset switching remains unverified.

One immediate Chromium request missed camera discovery. After discovery the front camera started four times at 1080p, then stalled. The driver's recovery ran on the next open. IR returned all 60 requested frames and RGB reopened at 1080p and 29.9 fps. Close the active camera before switching or retrying. A DL2 probe warning remains. Earlier short sleep tests passed on a previous image. Sleep on the final image and overnight drain remain unverified.

Run `./kit.sh doctor` from a desktop terminal after boot for the 28 checks. It queries the GPU and desktop services without capturing media. It checks device registration and cannot establish audio quality, a working camera stream or spoof resistance. Run `./test.sh` for offline checks only.

The six packages were built locally. The platform package adds model guards to the running sources. The SoundWire host package is an alternative wrapper around the tested components. The final combination of these new packages has not been installed on a fresh machine. A kernel or initramfs update may replace local fixes. Compare the new sources and recheck the boot image before switching.

## Credits and upstream status

Thanks to [Hiroyuki Ikegami (@ikegam)](https://github.com/ikegam) for both [camera drivers, tuning and session configuration](https://github.com/ikegam/surface-ultra-camera), the [button and light sensor work](https://github.com/ikegam/surface-ultra-misc), the stereo mic fix and testing on a second laptop.

The [Omarchy GPU guard](https://github.com/omacom/omarchy/pull/15888) merged separately. See [NVIDIA #1669](https://github.com/NVIDIA/open-gpu-kernel-modules/pull/1669), [Omarchy packages #5579](https://github.com/omacom/omarchy-pkgs/pull/5579) and [input draft #5064](https://github.com/omacom/omarchy-pkgs/pull/5064). The [maintainer track](kernel/README.md) stages newer input and GPU recipes separately. Publication on this fork does not mean Omarchy ships the full kit.

Keep upstream copyright and SPDX notices with each component. See [license texts](LICENSES/) and the [Omarchy lock plugin notice](face-unlock/LICENSE.omarchy). New kit scripts are GPL-2.0-only unless marked otherwise.
