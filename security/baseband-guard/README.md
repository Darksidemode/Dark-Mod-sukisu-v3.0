# Baseband-guard (BBG)

Baseband-guard is an LSM that blocks writes to the baseband/modem partitions
from inside the kernel, adding a layer in front of verified boot. Upstream project:
https://github.com/vc-teahouse/Baseband-guard

This directory holds a vendored copy of the upstream sources for this kernel tree
(Linux 5.4.302, SM6375 / veux).

## Provenance

* upstream repo: https://github.com/vc-teahouse/Baseband-guard
* vendored commit: `48d9fdea643bcb41d204541400e9d8656b97a54f` (branch `main`)
* license: GPL-2.0, SPDX headers kept exactly as upstream
* the 12 files below are byte-identical to the upstream blobs at that commit (verified by
  comparing git blob SHAs); `README.md` and `setup.sh` were written for this repo and
  are not upstream files

| file | upstream blob SHA |
| --- | --- |
| `Kconfig` | `e0dcf9ec08353c2debd20d80853a93e0c667d41c` |
| `Makefile` | `20ec3af32157624f96adfb32a3c8ef662630a4f9` |
| `baseband_guard.c` | `4f2080cc961852f77fb39e63c19dfa9b76a7353e` |
| `baseband_guard.h` | `5d6d5935960d04f21d718b6bf4a788f67e597f5e` |
| `blkdev_helper.c` | `38ab4645d7792764a40d08c5c6dc0f9a8678f901` |
| `blkdev_helper.h` | `a5e49bc0959fe33d11fcf17587e68d1fd68cc4a9` |
| `kernel_compat.h` | `a45e5fc385d2b0443fb380261ab97ffae2f6d87e` |
| `sepatch.txt` | `4f17c5399cc5e64c597c6b503d7c7653a2633e1e` |
| `tracing/Makefile` | `79f4e3dc665ae23d9b36bb142297183e02e6d1e3` |
| `tracing/tracing.c` | `5aa42ea8b990a5a39ededaed15c141af311cc4ad` |
| `tracing/tracing.h` | `d4a50f9d5fc570eb70f774487bef7a84b82c17b5` |
| `tracing/kernel_compat.h` | `76b48b9714c21e750f6e385341178567108a4c45` |

## Wiring (already applied in this repo)

1. `security/Makefile`
   * `subdir-$(CONFIG_BBG) += baseband-guard`
   * `obj-$(CONFIG_BBG) += baseband-guard/` (with a marker comment naming
     `baseband-guard/baseband_guard.o`, which makes the upstream installer skip its own
     Makefile edit)
2. `security/Kconfig`
   * `source "security/baseband-guard/Kconfig"` just before the closing `endmenu`
3. LSM registration
   * `security/baseband-guard/Makefile` fails the build on purpose when `baseband_guard`
     is missing from `CONFIG_LSM`, so the `config LSM` string defaults in `security/Kconfig`
     append `,baseband_guard` (last in the list) whenever `CONFIG_BBG=y`
   * with `DEFAULT_SECURITY_SELINUX` (the choice default in this tree) the effective value
     for `veux_defconfig` is
     `lockdown,yama,loadpin,safesetid,integrity,selinux,smack,tomoyo,apparmor,baseband_guard`
   * if your own defconfig pins `CONFIG_LSM` explicitly, append `baseband_guard` there
4. `arch/arm64/configs/veux_defconfig` already carries `CONFIG_BBG=y`

## Building

```sh
sh security/baseband-guard/setup.sh          # verify the wiring
make veux_defconfig                          # or your usual defconfig + fragments
make -j"$(nproc)" Image
```

`setup.sh --apply` appends the missing kbuild wiring lines for a tree that is not wired
at all; it is safe to re-run and never touches kernel config files.

## Notes / caveats

* Do not run the upstream `setup.sh` in this tree: the sources are already vendored here
  and upstream's installer would re-copy or symlink them.
* Kernel version: the vendored code uses modern LSM blob sharing. This tree (5.4.302)
  provides `struct lsm_blob_sizes` with `lbs_cred`, `DEFINE_LSM` and the 3-argument
  `security_add_hooks`, so the upstream compatibility path applies. Wiring and syntax were
  checked only; no compile or boot test was run here.
