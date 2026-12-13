# Surface Laptop Ultra audio

This is a kernel-specific trial for the **Microsoft Surface Laptop Ultra 2115, ARM64, 7.3.8-11-omarchy**. The MT8901 card needs link 0, both RT1320 amplifiers and the RT721 jack codec. The pad module programs GPIO66 and GPIO67 at load time. Keep these packages off other machines, including other N1X models.

## How the parts fit

| Recipe | What it provides |
| --- | --- |
| [soundwire](soundwire/PKGBUILD) | `sdw_pad_drive` before `soundwire_mtk`, the Surface machine table, the HiFi UCM profile and an optional settle service. |
| [rt1320](rt1320/PKGBUILD) | Defers capture mixer writes until attachment, accepts restoration of an unset R0 pair and limits stereo DMIC capture to DP8. |
| [rt721](rt721/PKGBUILD) | Remembers early ADC mux settings and applies the requested fields when the codec attaches. |

[Hiroyuki Ikegami (@ikegam)](https://github.com/ikegam/surface-ultra-misc/commit/0c9e10e2a4f743fa01f11d0fd5f45534809f934d) found the stereo DMIC port conflict. The [adapted patch](rt1320/rt1320-ports.patch) uses DP10 only for channels beyond the first two. Starting the microphone before playback used to reserve two channels while transmitting four.

The [public Surface audio baseline](https://gist.github.com/teo-casares/8b64949638e1952602a7f435bb34d5b8/a63605d55a8c8a30838e44b2035cebc887eafed0) supplies the machine patch, pads, UCM and settle helper. The service here uses a package-owned helper path. Keep the published RT1320 speaker ceiling of 75 (−9 dB). Linux lacks the vendor speaker protection and calibration on this setup. Do not copy another machine's calibration values.

## Build without installing

Use the `linux/` tree from [the combined kernel preparation](../kernel/prepare.sh) before applying any audio patches. Use matching `linux-omarchy` and `linux-omarchy-headers` 7.3.8-11, `base-devel`, `kmod`, `zstd` and `alsa-ucm-conf`. Run these commands as an ordinary user from the kit root, substituting the path to your prepared tree.

```sh
build=$(mktemp -d)
audio/stage.sh /path/to/combined/linux "$build/audio" &&
  for recipe in soundwire rt1320 rt721; do
    (cd "$build/audio/$recipe" && makepkg --cleanbuild --check) || break
  done
```

Staging copies only the required kernel files and package inputs into a new directory and checks all 36 SHA-256 values. Keep output outside this checkout. Each recipe builds external modules against the installed headers. The codec checks compare the compiled text sections to the tested builds. A source, kernel, compiler or module mismatch warrants review before installation. Do not skip the checks or reuse these modules on a newer release.

## Install and verify

These recipes pin both kernel and headers to 7.3.8-11. They increment the trial package releases for this dependency change. **Remove the trial packages before a kernel upgrade**, then review and rebuild for the new release. Do not bypass dependency checks. The module versions below refer to the original hardware run.

1. Confirm the exact product, running kernel and installed headers. Save your current boot image, UCM files, service state and module configuration. Ensure you have a recovery boot option. Identify any previously installed modules with `dkms status` and `modinfo -n soundwire_mtk`.
2. **Already using n1x-surface-audio DKMS or an equivalent setup?** Keep your existing host, pad, routes and service. Skip the soundwire archive. Avoid mixing host implementations or overwriting unmanaged files. On a clean stock system, review the soundwire archive's contents first. It installs a new packaging of the tested components. That installation path still needs a clean-machine test.
3. Use `sudo pacman -U` with the exact archive paths from the successful builds in one transaction. Include the two codec packages and, only on a clean stock setup, the host package. Run `sudo sh -c 'umask 022 && depmod -a 7.3.8-11-omarchy'`. Check the selected modules below before rebooting. Keep any existing custom boot image backed up through package transactions.
4. The optional `n1x-sdw-settle.service` waits for the card and requests a link reset if the debugfs control is writable. The test machine used this workaround. Only if needed, enable it for next boot with `sudo systemctl enable n1x-sdw-settle.service`. Do not start it during a session or unload live audio drivers.
5. Reboot once with the rest of the kit. Check `cat /proc/asound/cards` for `mt8901soundwire` and `wpctl status` for the speakers, headphones, headset and internal microphone. The HiFi profile uses PCM0 and PCM8 for speakers and internal capture. It leaves Pro Audio available.

```sh
for module in soundwire_mtk sdw_pad_drive snd_soc_rt1320_sdw snd_soc_rt721_sdca; do
  echo "$module"
  modinfo -F srcversion "$module"
  cat "/sys/module/$module/srcversion"
done
```

The selected versions on disk and the live versions in sysfs should agree after reboot.

| Module | Expected srcversion |
| --- | --- |
| soundwire_mtk | `54BCAD2DDC0A3248CC17394` |
| sdw_pad_drive | `8FDC9D844C84CEBF9448291` |
| snd_soc_rt1320_sdw | `2357947599319CE303427B6` |
| snd_soc_rt721_sdca | `B45C17438C1FE0ED51B81DB` |

## Evidence and limits

On December 12, 2026, the combined boot loaded RT1320 release 3 and RT721 release 1 over the existing DKMS host. Both amps and the jack codec attached. Early mixer and R0 errors were absent. With the internal digital microphone already active, silent speaker playback and capture advanced together at 48 kHz, stereo, S24_LE. No SoundWire clash or exhausted alert retry occurred. An earlier listening test confirmed both channels before the final RT1320 revision. A DL2 discovery warning remained on the unused PCM2 path. Wired headset switching and long suspend were unverified.

The three archives built locally. In an isolated module tree, depmod selected all four expected versions and restored the original selections after removal. The optional host archive has only this offline verification.

## Rollback

Disable the settle service first if you enabled it for this installation. Run `sudo pacman -R n1x-ultra-rt1320-trial n1x-ultra-rt721-trial` and remove `n1x-ultra-soundwire-trial` only if you installed that archive. Restore any earlier configuration, rerun depmod as above and check module paths with `modinfo -n`. Reboot to change the loaded modules. A different boot entry alone leaves the overrides active on the same kernel release.
