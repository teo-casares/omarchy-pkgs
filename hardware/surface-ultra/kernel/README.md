# Surface Laptop Ultra kernel and graphics

Choose one source tree. **Combined** reproduces the four source changes that ran together on the laptop. **Packages** stages the newer Omarchy recipes for maintainers. Applying both to one tree would duplicate the input and NVIDIA fixes.

Run these commands from the kit root. `kernel/prepare.sh` needs Bash, Git, GNU patch, coreutils, tar, xz and awk. It reads local Git objects at pinned commits and writes to a new directory. It never installs a kernel, loads modules or touches the boot menu.

## Combined · 7.3.8-11-omarchy

Use a separate workspace with room for the extracted kernel and NVIDIA trees. The script checks the Linux archive digest and the patched files against [the exact four source hashes](combined/sources.sha256).

```bash
work=$(mktemp -d)
git clone --no-checkout https://github.com/omacom/omarchy-pkgs.git "$work/pkgs"
git clone --depth 1 --branch 620.85.02 --no-checkout \
  https://github.com/NVIDIA/open-gpu-kernel-modules.git "$work/nv"
curl -fL https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.8.tar.xz \
  -o "$work/linux-7.3.8.tar.xz"
kernel/prepare.sh combined "$work/pkgs" "$work/linux-7.3.8.tar.xz" \
  "$work/nv" "$work/combined"
audio/stage.sh "$work/combined/linux" "$work/audio"
```

The [Omarchy ARM64 recipe](https://github.com/omacom/omarchy-pkgs/tree/0be5e2988aee7485166339c35e7cdebb694704ef/pkgbuilds/linux-omarchy-aarch64) supplies 742 Linux patches and eight [NVIDIA 620.85.02](https://github.com/NVIDIA/open-gpu-kernel-modules/commit/f6913565e860631c94879f463d0f3e0a7e7da9e2) patches. The kit applies these in recipe order with zero fuzz, then applies the following changes.

| File | Purpose | Surface result on December 12, 2026 |
| --- | --- | --- |
| [serial.patch](combined/serial.patch) | Keep the fallback baud exact and allow a clipped third attempt when both the requested and old rates are invalid. The existing 55 MHz UART helper remains necessary. | No serial warning. The Surface controller reported battery, power and fan data. This changes generic serial code. Other UARTs need broader testing. |
| [acpi.patch](combined/acpi.patch) | Match both the Microsoft vendor and exact product name to expose the power controller. A separate DMI table preserves the type layout of this build. | Built-in keyboard unlocked the encrypted disk without `acpi_osi=!`. Keep the early I²C modules in the initramfs. |
| [hid.patch](combined/hid.patch) | Mark ELAN `04f3:3358` as a pressure pad. | The live driver exposed properties `0x85`. Movement, clicking and scrolling worked. The existing libinput override was still present. |
| [nvidia.patch](combined/nvidia.patch) | Skip early runtime D3 selection on the integrated `10de:2e03` GPU with subsystem `1414:0109` when rail gating is unsupported. | Both startup translation faults disappeared with automatic policy. Three GPU workload rounds passed. Battery impact is unknown. |

### Build boundaries

The output contains prepared sources. A kernel build still needs a matching configuration, toolchain and module tree. Follow the pinned recipe for the release suffix, configuration and build flags. The hardware build used the packaged 7.3.8-11 header configuration and localversion files. It matched stock kernel BTF byte for byte, all 15,736 built-in symbol CRCs and all 61 HID import CRCs. Never assume those checks pass because two kernels share a release string.

For a full rebuild, build the kernel and all matching modules together. Build the **five** NVIDIA modules as a set against that kernel. Building the main driver alone lost a coherent-memory feature check. The existing carveout helper must load before NVIDIA. Retain a separate known-good boot entry and preserve the storage, encryption and input drivers in the early image. Check [boot settings](../boot/) and [platform modules](../platform/) before integration. The GPU change passed a short sleep on an earlier image. The combined image still needs a sleep test.

## Packages · candidate for maintainers

Use the same `$work/pkgs` clone or another clone with [the pinned base](https://github.com/omacom/omarchy-pkgs/commit/cb93a1be6e10ecbb345a3a6eda8ec3ef2b0c58e9).

```bash
kernel/prepare.sh packages "$work/pkgs" "$work/packages"
bash "$work/packages/tests/nvidia-open-lockstep.sh"
```

[stacked.diff](stacked.diff) combines the local refresh of [input PR #5064](https://github.com/omacom/omarchy-pkgs/pull/5064) and [GPU PR #5579](https://github.com/omacom/omarchy-pkgs/pull/5579). The driver change is also in [NVIDIA #1669](https://github.com/NVIDIA/open-gpu-kernel-modules/pull/1669). The input change here uses the normal DMI table for a full rebuild. The generic serial patch remains separate. Both original candidates targeted release 13, so the combined example uses 7.3.8-14 and 620.85.02-4. Recheck release numbers and patches against current upstream before submission.

The script checks [all seven output files](packages.sha256). Both merge orders produced Git tree `3c441959ecd854f5a36a9d72b8a978e79968b7f9`. Recipe checks and NVIDIA source preparation passed. Neither a complete release package build nor a fresh installer boot was verified. Machine-specific images and local configuration stay outside this kit.
