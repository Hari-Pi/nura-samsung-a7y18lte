# Nura (postmarketOS) for the Samsung Galaxy A7 (2018)

Packages for running Nura/postmarketOS on the Samsung Galaxy A7 (2018),
codename `a7y18lte` (Exynos 7885), with a mainline-based Linux 7.2 kernel.

| Package | What it is |
|---|---|
| `linux-samsung-a7y18lte` | Kernel: mainline-based tree plus the patches in this directory (USB, PMIC, touch, thermal, DVFS, Wi-Fi, hardware video codec, device tree) |
| `device-samsung-a7y18lte` | Device package: deviceinfo, modules, udev rules and small services |
| `mesa-a7y18lte` | Mesa fork with fixes for the Mali-G71 GPU (see its README) |
| `boot/` | uniLoader patch and tools for building the BOOT image |

## Status

Category: **testing** (pmaports device categorization). Device-specific notes:

- The phone boots through [uniLoader](https://github.com/ivoszbg/uniLoader), packed into the stock BOOT image.
- Firmware is not included in this repository. The device package copies the video codec firmware from the phone's own `VENDOR` partition at boot.
- Hardware video decoding (H.264, HEVC, VP8, VP9) and encoding (H.264) work through V4L2 (`/dev/video0`, `/dev/video1`).

## Building

Packages are built with [pmbootstrap](https://gitlab.nura.eco/nura/pmbootstrap):

```bash
git clone https://gitlab.nura.eco/nura/pmaports.git
ci/sync-pmaports.sh pmaports
pmbootstrap --aports "$PWD/pmaports" build linux-samsung-a7y18lte device-samsung-a7y18lte
```

CI (`.github/workflows/build.yml`) does the same on every push and pull request
and uploads the `.apk` files as a build artifact. Tags `v*` also build the Mesa
fork and attach all packages to a GitHub release.

## Installing

1. `pmbootstrap init` (device `samsung-a7y18lte`, channel `edge`, systemd), then `pmbootstrap install`.
2. Read your phone's stock BOOT image and extract its DTB with `boot/dtbh.py unpack`.
3. Build the BOOT image: `boot/pack-boot.sh <rootfs>/boot BOOT.img <dtb> pmos-boot.img`.
4. Flash `pmos-boot.img` to BOOT and the rootfs to USERDATA.

Only write the BOOT and USERDATA partitions. Do not touch EFS or other
partitions; they hold data unique to your phone.

## Roadmap

See `ROADMAP.md`.

## Licenses

Kernel patches and device tree: GPL-2.0-only. Mesa fork: as upstream Mesa.
Everything else (device package files, scripts): MIT, see `LICENSE`.
