# Surface Laptop Ultra power button and ambient light sensor

These two modules come from [Hiroyuki Ikegami’s Surface Laptop Ultra drivers](https://github.com/ikegam/surface-ultra-misc).
Both check the Microsoft Surface Laptop Ultra DMI strings. Install matching kernel
headers for DKMS. The ACPI device IDs load the modules at boot. For a live test, run

```sh
sudo modprobe n1x_power_button
sudo modprobe n1x_spi_hid
grep -A7 'Surface Laptop Ultra Power Button' /proc/bus/input/devices
for d in /sys/bus/iio/devices/iio:device*; do
  [ -r "$d/name" ] && [ "$(cat "$d/name")" = als ] || continue
  cat "$d/in_illuminance_raw" "$d/in_illuminance_scale"
done
```

The power button driver uses the power pin on MSHW0040. The two floating
volume pins stay untouched. The sensor driver binds only to MSFW1111, the
Surface sensor hub. Multiply the raw reading by the scale to get lux.
Brightness policy stays with the desktop.

The package is for the Omarchy kernel that skips MSHW0040 on this model and
leaves SPI_HID_ACPI disabled. Check for an existing owner of either device
before using it on a different kernel. If you installed the same modules with
the upstream scripts, remove those DKMS registrations before switching.
