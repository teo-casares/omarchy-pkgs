# Platform modules and power policy

[Build the platform package](../../../pkgbuilds/surface-ultra-platform-dkms/PKGBUILD) with the headers for the intended Omarchy kernel. The package supplies DKMS source trees and `surface-ultra-check`. A package transaction can trigger DKMS and initramfs hooks. Keep your recovery entry and a copy of the working EFI files before installing. Do not overwrite a matching hand-installed DKMS tree or register the same module twice.

| DKMS source | Purpose | Required order |
| --- | --- | --- |
| `n1x-carveout-memmap/1.0` | Fill missing memory map entries for the two observed GPU ranges | Before any NVIDIA module, including inside the boot image |
| `surface-n1x-ssam/2.0` | UART workaround and MSHW0733 client registration for battery, charger, temperatures and fan | Clock helper before the stock Surface aggregator |
| `surface-n1x-pprof/2.0` | Expose the EC performance profile | After the hub, in place of the stock platform profile module |

All four entry points in this package check the exact DMI vendor and product before touching devices. The packaged guards were compile-tested. The hardware session used the original local sources. The GPU address ranges and UART divisor workaround are firmware and kernel specific. Recheck them after an update. In particular the 55 MHz helper compensates for the 32-bit divisor calculation in this driver version. The physical clock is 52 MHz.

## Activation order

1. Compare the memory map against the ranges in [the helper](../../../pkgbuilds/surface-ultra-platform-dkms/n1x_carveout_memmap.c). If they differ, stop. Build and install the package only on this model. Check `dkms status` for the target release and `modinfo -k RELEASE -n MODULE` for each module before changing load order.
2. Review the two `.conf` files in [policy](policy/). Merge the soft dependencies into `/etc/modprobe.d` and blacklist the stock profile driver only if the replacement built. The [udev rule](policy/72-n1x-platform-profile-ppd.rules) refreshes power-profiles-daemon when the platform device arrives. Compare with existing rules before adding it.
3. Follow the [early boot checklist](../boot/README.md). Keep a CPU recovery path. Never unload the live memory helper or graphics stack.
4. After login check `powerprofilesctl`, battery and charger readings. Review thermal readings and fan response independently. The [fan script](policy/n1x-fan) and its service are an optional host policy specific to this test machine. They write fan targets. They are deliberately left disabled. The diagnostic reports a missing fan service when you use a different policy.

The optional brightness service uses the ambient light driver from [@ikegam](https://github.com/ikegam/surface-ultra-misc) and the NVIDIA backlight. Its [sleep hook](brightness/n1x-auto-brightness.sleep) stops writes over suspend. Keep the service and hook together. The [lid hook](lid-wake/n1x-lid-wake) changes input wake settings while the lid is closed. Confirm another wake path before adopting it. These scripts are provided for review. Their service files use `/usr/local/sbin`, systemd units and system-sleep hooks and are outside the DKMS package.

## Updates and rollback

The [post-transaction check](policy/n1x-dkms-check) and [pacman hook](policy/95-n1x-dkms-check.hook) target the original machine's DKMS audio setup and optional fan service. They expect `n1x-surface-audio`. Leave them out when using the version-specific SoundWire package. A successful DKMS check does not establish that the replacement kernel contains the input or serial fixes.

To roll back, restore your previous module order, profile driver and boot configuration as a set. Restore a known-good matching kernel and module tree before retiring the DKMS package. Never leave a boot image loading NVIDIA without its required memory helper. Disable any optional policies you enabled and restore their prior files. Keep the recovery entry until the old stack has booted.
