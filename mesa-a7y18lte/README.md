# mesa for the A7 (Mali-G71)

Alpine's `main/mesa` with two Mali-G71 fixes. The G71 (GPU arch 6.0) has no `CLPER` cross-lane read, which Mesa assumes it has:

- **bifrost:** the NIR pass `bifrost_nir_lower_g71_derivs` computes fragment derivatives (`dFdx`, `dFdy`, `fwidth`) without cross-lane reads. Interpolated inputs are differentiated by interpolating at ±0.25 px; everything else goes through the chain rule, selects and phis. Where the chain rule stops at a texture read (r102), the value is recomputed at the neighbouring pixel and the one-pixel difference is used. Values that cannot be recomputed (memory with side effects, phis) read 0. Switches: `PAN_G71_DERIV=0` turns the pass off; `PAN_G71_DERIV_LOG=1` logs every derivative to stderr; `PAN_G71_DERIV_NOTEX=1` turns the texture part off (use with `MESA_SHADER_CACHE_DISABLE=true`).
- **panvk:** on the G71 only `VK_SUBGROUP_FEATURE_BASIC_BIT` is advertised, and the ballot, vote and rotate extensions are off. They gave wrong results and GPU faults.


The device package's renderer check (`/usr/libexec/a7y18lte/a7-gsk-renderer.sh`) looks for the string `G71 has no cross-lane reads` in `libgallium`. Keep that log message in the patch, or GTK falls back to `cairo`.

## Rebasing onto a new Mesa version

1. Get Alpine's current aport and see what changed:
   ```bash
   curl -sfL -o /tmp/APKBUILD.alpine https://gitlab.alpinelinux.org/alpine/aports/-/raw/master/main/mesa/APKBUILD
   diff <(grep -v '^#' APKBUILD) /tmp/APKBUILD.alpine | less
   ```
   Carry over Alpine's changes: `pkgver`, sources, the crate versions, `makedepends`, patches. Keep this fork's differences:
   - `pkgrel` 100 or higher;
   - `arch="aarch64"`;
   - trimmed drivers (`panfrost,llvmpipe,zink` / `panfrost,swrast`);
   - no rusticl, VA or codecs;
   - `!pmb:crossdirect`;
   - clang, libclc and spirv-llvm-translator in the main `makedepends`.
2. Rebase the patch on the new source tree:
   ```bash
   tar xf mesa-<new>.tar.xz && cd mesa-<new>
   patch -p1 --dry-run < ../0001-panfrost-g71-derivatives-without-clper.patch
   ```
   If hunks fail, re-apply by hand. The pass is one block in `src/panfrost/compiler/bifrost/bifrost_nir.c`, called just before `nir_lower_is_helper_invocation` in `bifrost_postprocess_nir`; the PanVK part is in `panvk_vX_physical_device.c`. Regenerate the patch with `git diff`.
3. Update checksums (`pmbootstrap checksum mesa`) and build (`pmbootstrap build mesa`), or push and let CI build it.
4. On the phone, check GLES and Vulkan rendering (for example with deqp/VK-GL-CTS). Expect no GPU faults; the only known failures are `glsl.derivate.*texture*`.
