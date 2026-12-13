# Boot and recovery

Use a working GRUB installation with a separate, known-good Omarchy entry. Preserve Windows and the text or CPU recovery path. Record your existing boot arguments and back up the EFI partition separately before package transactions. The example has no device identifiers or encryption settings.

## Input and graphics

1. Keep the storage, encryption, filesystem and keymap hooks from your working image. Compare [the early I2C modules](omarchy-n1x-input.conf) with your mkinitcpio configuration. Include HID and HID multitouch support before the unlock prompt.
2. Keep the working entry's `acpi_osi=!` override until the new kernel includes the exact Surface ACPI fix. The combined test omitted it from both the embedded and GRUB command lines. The normal fallback kept it. The [libinput override](surface-laptop-ultra.quirks) remained in place during testing. Merge the section if needed instead of overwriting other local quirks.
3. Compare the [NVIDIA module order](nvidia.conf) and [soft dependency](../platform/policy/n1x-carveout-memmap.conf) against the target initramfs. The memory helper precedes NVIDIA. Keep the complete matching driver set and firmware in the image. Check the contents with `lsinitcpio` before selecting it. Retain the original GPU-disabled recovery entry.
4. The tested setup used `modprobe.blacklist=gpio_keys` with the dedicated power button module, `module_blacklist=nouveau` for NVIDIA and `power_wrap_drv.usb4_release=0` for docking. Keep local root and encryption arguments. Boot a separate entry first and verify the keyboard at disk unlock.

## Default selection on the test laptop

[GRUB example](surface.cfg.example) shows the conditional selection used here. Adapt the example to the existing menu and boot partition. The parent menu must already export `root_args` and `power_args` and define a working `omarchy-gpu` entry. Preserve the normal entry unchanged. Confirm default selection with a disposable boot disk before adopting it.

The example uses FAT modification times. A newer or equally dated normal image makes GRUB select normal Omarchy. Restoring an old timestamp or copying a stale test file can defeat that rule. Verify the actual kernel and installed modules after updates. Remove the example stanza before retiring the optional image.

If input, graphics or boot fails, select normal Omarchy. A kernel choice alone does not undo module overrides on the root filesystem. For a broken audio or camera override use the subsystem rollback instructions or a pre-install snapshot. Never try to repair the active display by unloading its kernel modules.
