# Microsoft Surface Laptop Ultra cameras on Omarchy

Hiroyuki Ikegami ([@ikegam](https://github.com/ikegam)) wrote the
[front and IR camera drivers](https://github.com/ikegam/surface-ultra-camera)
and provided the libcamera tuning and WirePlumber configuration. This package
builds his drivers for the NVIDIA N1X Surface Laptop Ultra and installs the
camera configuration. Install headers for your kernel before
installing the package so DKMS can build the two modules.

## Firmware

Copy NVIDIA’s signed `nvCCU.img` from this laptop’s Windows installation.
The file lives under `Windows/System32/DriverStore/FileRepository/nvccu.inf_arm64_*`.
See [the upstream firmware guide](https://github.com/ikegam/surface-ultra-camera/tree/main/firmware)
for extraction instructions. From the directory containing the image, run

```sh
sudo install -Dm644 nvCCU.img /usr/lib/firmware/nvidia/n1x/nvCCU.img
```

The image stays on your machine. Install the package and reboot when convenient.
This loads the CCU firmware, starts the camera driver and applies the session
settings for libcamera’s CPU image processor.

## Use

Select **Surface Front Camera** for 1080p video. The two cameras share one
capture path. Close the front camera before opening **Surface IR Camera**.
Apps that require colour video may only offer the front camera.

For Chromium, run `omarchy-chromium-add-feature WebRtcPipeWireCamera` and fully
restart the browser. Camera permissions are managed per site.

Check discovery with `wpctl status` and, with libcamera-tools installed, `cam -l`.
If the cameras are missing, check `dkms status` and the kernel log with
`journalctl -k -b -g 'surface-ccu-boot|surface-ultra-cam'`.

## Transient front-camera memory shortages

This local build retries failed allocations of the first four raw front
buffers after interruptible waits of 20 and 40 ms. The driver's 120 ms
retry window covers the entire request. An allocation already in progress
can still take longer, and severe fragmentation can still prevent a start.
Close other camera clients, let heavy workloads settle and try again.
The IR queue continues to use @ikegam’s original allocation path.
