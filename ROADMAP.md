# Roadmap

Where this port is going, roughly in order. Category terms follow the
[pmaports device categorization](https://docs.nura.eco/pmaports/main/packaging/device-categorization.html).

## 1. Repository and CI (now)

- [x] Packages: kernel, device, Mesa fork; BOOT image tools.
- [x] CI builds the kernel and device package on every push; Mesa on tags.
- [ ] First green CI run; fix anything that only shows on a clean runner.
- [ ] Signed APK repository from releases (persistent signing key as a repo secret), so phones can `apk upgrade` from it.

## 2. Submit to pmaports as `testing`

Requirements: close-to-mainline kernel, LLVM build, port builds, device boots.

- [ ] Wiki page with install steps (BOOT image via uniLoader, which partitions to write).
- [ ] Run `pmbootstrap lint` and the pmaports CI checks (apkbuild-lint, device linter, checksums) locally.
- [ ] Decide where the Mesa fork lives: upstream the G71 derivative fix to Mesa, or keep it here until then (pmaports does not want device forks of common packages).
- [ ] Open the merge request: `device/testing/device-samsung-a7y18lte` and `linux-samsung-a7y18lte`.

## 3. Send kernel patches upstream

The kernel carries 22 patches. Order by how self-contained they are:

- [ ] Small, generic: USB PHY, mailbox, watchdog, reboot mode, touch (IST4050), thermal (TMU).
- [ ] Device tree for `a7y18lte` and the Exynos 7885 additions.
- [ ] Hardware video codec (MFC v11.2) support and its fixes (capture/input sizes, abort race, encoder timestamps and headers).
- [ ] Larger: PMIC/DVFS clocks, CPU hotplug, USB switch (S2MU005).
- [ ] Wi-Fi (SCSC): out-of-tree quality; needs a rewrite before it can go upstream.

## 4. Move toward `community`

- [ ] Kernel passes `pmbootstrap kconfig check --community` (`pmb:kconfigcheck-community`).
- [ ] Kernel updates install themselves (`deviceinfo_flash_kernel_on_update`), which needs the BOOT image to be built on the phone.
- [ ] Kernel kept within 6 months of upstream, updated over 3 releases.
- [ ] Join release testing.

## Known gaps

- Encoder output does not signal colour range; default bitrate is high.
- MFC power domain stays on (measured savings were within noise).
