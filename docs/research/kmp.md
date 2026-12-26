# KMPs for kernel-cachyos

decisions.md "KMPs for kernel-cachyos". Packages: `xpadneo/`, `xone/`, later
`nvidia-open-driver-G07-signed/`.

## Sources match Factory (checked 2026-12-09)
| Package | GitHub tag archive | Factory tarball | sha256 |
|---|---|---|---|
| xpadneo 0.10.5 | `atar-axis/xpadneo/archive/refs/tags/v0.10.5.tar.gz` | `xpadneo-0.10.5.tar.gz` | `084c1ef5…` (identical) |
| xone 0.5.8 | `dlundqvist/xone/archive/refs/tags/v0.5.8.tar.gz` | `v0.5.8.tar.gz` | `f1905d50…` (identical) |

## Local build (2026-12-09)
Local builds don't fetch `#!RemoteAsset`, and `kernel-cachyos-devel` comes from the
published `:Kernel` repo. obs-build has no project key, so `--nosignature` (digests are
still checked):
```
cp -a xpadneo build-out/src/ && curl -fsSLo build-out/src/xpadneo/v0.10.5.tar.gz <archive URL>
tools/local-build build-out/src/xpadneo -- --nosignature \
  --repository https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Kernel/x86_64_v3/ \
  --repository https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/
```
NVIDIA: same command with `620.85.02.tar.gz` (GitHub tag archive) in the copy; 99 s.

| Result | xpadneo | xone | nvidia-open-driver-G07-signed |
|---|---|---|---|
| RPMs (no main package) | `xpadneo-kmp-cachyos-0.10.5_k7.3.8_1` | `xone-kmp-cachyos-0.5.8_k7.3.8_1` | `nvidia-open-driver-G07-signed-kmp-cachyos-620.85.02_k7.3.8_1` |
| Modules in `/usr/lib/modules/7.3.8-1-cachyos/updates/` | `hid-xpadneo` | 9 `xone_*` | `nvidia`, `-drm`, `-modeset`, `-uvm` |
| Requires | `kernel-cachyos`, `xpadneo = 0.10.5`, 67 `ksym(cachyos:…)` | `kernel-cachyos`, `xone = 0.5.8`, 193 ksym | 843 ksym, `group(video)`, `perl-Bootloader`, `update-alternatives`, `(nvidia-common-G07 = 620.85.02 if nvidia-compute-utils-G07 = 620.85.02)` |
| Provides | `xpadneo-kmp = 0.10.5` | `xone-kmp = 0.5.8` | `nvidia-open-driver-G07-signed-kmp = 620.85.02`, `open-driver-non-cuda-variant` |
| Supplements | template's `packageand(kernel-cachyos:…)` | same | same + Factory's G06 → G07 `packageand()`; no modalias |
| rpmlint (all filtered, with reasons) | `suse-zypp-packageand` | same | same, `kmp-excessive-supplements`, `kmp-missing-requires kernel-cachyos` (ksyms tie it; Factory has none); warning `self-obsoletion` (Factory's) |

None of Tumbleweed's KMPs carry `modalias()` Provides either (`tools/tw-pkg info xone-kmp-default`).

- Local modules are unsigned (no project cert); OBS signs them (`needssslcertforbuild`,
  `BRP_PESIGN_FILES`), see "OBS build" below.
- No `-c` cert option: no `-ueficert` subpackage, kernel-cachyos ships the cert.
- `tools/check` can't parse KMP specs (needs a kernel tree in `/usr/src/linux-obj`), so it
  skips rpmlint/spec-cleaner for them; the built RPMs are rpmlinted by the build.
- Local NVIDIA modules are plain `.ko`: `BRP_PESIGN_COMPRESS_MODULE=zstd` acts in OBS's
  signing step.

## Install test (2026-12-09)
`tests/kmp/install-test.sh` (run command in its header), in `opensuse/tumbleweed`, with
`--no-recommends`. kernel-cachyos 7.3.8.1-1.1 came from a local plaindir copy
(`-e KERNEL_REPO=dir:/krepo`), because downloadcontent2 serves `home:` repos at ~150 KB/s
(227 MB RPM). NVIDIA ran with `EXTRA_REPO` = NVIDIA's Tumbleweed repo and
`EXTRA_PKGS="nvidia-video-G07 nvidia-open-driver-G07-signed-kmp-meta"`.

| Check | xpadneo | xone | NVIDIA |
|---|---|---|---|
| install pulls kernel-cachyos, no `kernel-default`/`-kmp-default`/`-longterm` | PASS | PASS | PASS |
| userspace at the KMP's version | xpadneo 0.10.5 | xone 0.5.8 (+ `xone-dongle-firmware`) | nvidia-video-G07 620.85.02, `-kmp-meta` 620.85.02-51.1 |
| ksym Requires resolve | 67 | 193 | 843 |
| `modinfo` vermagic `7.3.8-1-cachyos` | 1/1 | 9/9 | 4/4 |
| remove | PASS | PASS | PASS |

- With the meta installed, `nvidia-common-G07`'s `-kmp = 620.85.02` require is met by our
  KMP; zypper picked no `-kmp-default` (Tumbleweed's is 620.73.04 today, so this doesn't yet
  show which provider zypper prefers at equal versions; install `-kmp-cachyos` explicitly).
- NVIDIA's packages need `--auto-agree-with-licenses` (EULA).
- Log noise in the container, same for all three: `pam_pwquality.so is not installed`,
  `cannot create symlinks /boot/vmlinuz` (no bootloader or `/boot` in the image).
- Not tested here: module loading (needs a VM or hardware) and OBS signing.

## NVIDIA G07 (non-CUDA), checked 2026-12-09
Our copy: `nvidia-open-driver-G07-signed/` (620.85.02). Factory sources:
`tools/tw osc ls openSUSE:Factory nvidia-open-driver-G07-signed`.

**Sources.** GitHub tag archive 620.85.02 = Factory's `open-gpu-kernel-modules-620.85.02.tar.gz`
(sha256 `afdbd06c…`, identical). Kept from Factory: `preamble`, `kmp-filelist`,
`kmp-post.sh`, `kmp-trigger.sh`, `my-find-supplements`, `pesign-spec-macros`,
`pesign-copy-sources` (minus `Check4WrongSupplements.sh`), `pci_ids-620.85.02`,
`fix-objtool-warnings.patch`, `_constraints`. Dropped: `_multibuild` and everything CUDA
(`linux-7.4.patch` is applied only to the cuda flavor), aarch64, the `-devel`, `-check` and
`nv-prefer-signed-open-driver-G07` subpackages, `group-source-files.pl`,
`Check4WrongSupplements.sh`, and `pci_ids-supported` + `json-to-pci-id-list.py` (not used
by the build). `kmp-post.sh`/`kmp-trigger.sh` are RPM fragments, so `tools/check` skips
shellcheck for a shebang-less `.sh` next to a spec.

**Spec changes.** `# needssslcertforbuild`; BuildRequires `kernel-cachyos-devel` +
`kernel-macros` instead of `kernel-source`/`kernel-syms`(`-longterm`); `cachyos` flavor;
`%kbuildver` from `make kernelrelease` (7.3.8-1-cachyos → `7.3.8_1`, as kernel-macros
derives the KMP suffix), since kernel-cachyos' RPM version (7.3.8.1) has four fields. The
kernel is GCC-built with `LTO_NONE`, so Factory's `CC=gcc` fits.

**How NVIDIA's userspace finds the KMP** (NVIDIA repo `download.nvidia.com/opensuse/tumbleweed/`):
- `nvidia-video-G07 = 620.85.02` → `nvidia-common-G07 = 620.85.02` → requires
  `(nvidia-open-driver-G07-signed-kmp = 620.85.02 if nvidia-open-driver-G07-signed-kmp-meta)`.
- `nvidia-open-driver-G07-signed-kmp-meta` (NVIDIA repo) requires
  `nvidia-open-driver-G07-signed-kmp` + `open-driver-non-cuda-variant`; our preamble
  provides both. Its hardware Supplements are `(kernel-default|kernel-longterm and
  modalias(pci:v000010DEd…))` (Factory emptied `pci_ids-<ver>` for this, boo#1246010),
  so nothing selects it on a kernel-cachyos-only system: the first-boot helper must
  install the meta and `nvidia-open-driver-G07-signed-kmp-cachyos` explicitly.
- Versions on 2026-12-09: NVIDIA userspace 620.85.02, Factory 620.85.02, but Tumbleweed's
  published `-kmp-default` is still 620.73.04. Tracking Factory keeps us in step with
  NVIDIA's repo; a Factory that leads NVIDIA's repo would break the `= version` require.

## OBS build (2026-12-09)
Metas from `obs/packages/` applied to `:Kernel` after commit 92145e1. Checked with
`osc getbinaries … x86_64_v3 x86_64` and `modinfo -F signer,sig_key` on the extracted modules.

| Check | xpadneo | xone | NVIDIA |
|---|---|---|---|
| scmsync fetches the `#!RemoteAsset` GitHub tag archive | `v0.10.5.tar.gz` | `v0.5.8.tar.gz` | `620.85.02.tar.gz` |
| Build (r1, with the pesign repackage pass) | succeeded | succeeded | succeeded |
| Modules signed: signer `home:johnny_swingdice OBS Project`, sha256, sig_key `79:F7:B4:…:5A:33` (= `:Kernel` cert serial, the cert kernel-cachyos is built with) | 1/1 | 9/9 | 4/4, as `.ko.zst` |
| OBS rpmlint | 0 errors | 0 errors | 0 errors; warning `self-obsoletion` (Factory's) |

Release on OBS is `1.1` (`*-kmp-cachyos-<ver>_k7.3.8_1-1.1.x86_64.rpm`).

## Module loading in a VM (2026-12-10)
`RPMS=build-out/obs-kernel-7.3.8 KMPS=build-out/obs-kmp tests/kernel-cachyos/vm-boot-test.sh`,
then the same with `SECUREBOOT=1` (QEMU/KVM + OVMF, Microsoft keys). Inputs: kernel-cachyos
7.3.8.1-1.1 and the three OBS KMPs above (release 1.1), installed together with
`--no-recommends`. The kernel's %post queues the `:Kernel` cert for MOK enrollment; the
KMPs bring no cert of their own and rely on it.

| Check | SB off | SB on (`lockdown integrity`, OBS cert in MOK) |
|---|---|---|
| zypper install, initrd, grub.cfg, default boot into 7.3.8-1-cachyos | PASS | PASS |
| NVIDIA: `nvidia`, `nvidia-modeset`, `nvidia-drm`, `nvidia-uvm` fail with ENODEV (signature accepted, no GPU) | 4/4 | 4/4 |
| xone: 9 modules load, taint `O` only (out-of-tree, no `E` unsigned) | 9/9 | 9/9 |
| xpadneo: `hid-xpadneo` loads, taint `O` only | 1/1 | 1/1 |
| Kernel log `err` and above | `NVRM: No NVIDIA GPU found.` (expected), TDX not supported by host | same |

Total: 0 failures in both runs. Logs: `build-out/vm/run{,-sb}/`. Not tested: real hardware
(an NVIDIA GPU, an Xbox dongle or controller).

## Factory sync (`tools/kmp-sync`, 2026-12-10)
Factory reads need no OBS account: `https://api.opensuse.org/public/source/openSUSE:Factory/<pkg>`
serves file lists, files, `_history` and `?rev=N`. src.opensuse.org's `pool/` git is not a
usable source: its `factory` branch had xpadneo 0.9.7 while Factory had 0.10.5. Published
userspace versions come from one `opensuse/tumbleweed` container with NVIDIA's repo added
(`zypper se -s --match-exact`, about 14 s). Baselines set: xpadneo r4, xone r5, NVIDIA r28.

| Test | Result |
|---|---|
| `tools/kmp-sync --check <pkg>`, all three | `changed=0`, baseline is the newest revision |
| NVIDIA copy reset to r27 (620.73.04), `--published 620.85.02` | syncs to r28 with no review; spec identical to our hand-made 620.85.02 one (sha256 `afdbd06c…`, GitHub archive md5 = Factory's tarball), `pci_ids-620.73.04` -> `pci_ids-620.85.02`, Factory's r28 `.changes` entry inserted |
| xpadneo copy reset to r2 (0.10), `--published 0.10.5` | skips r3 (0.10.1 not published), syncs to r4, review: Factory's spec changed License GPL-3.0-only -> GPL-2.0-only |

The workflow itself has not run on GitHub yet.

## Conditional Requires on kernel-cachyos (2026-12-10)
Question: does a noarch meta with `Requires: (<name>-kmp-cachyos if kernel-cachyos)` pull the
KMPs only where kernel-cachyos is installed, in either order, with Recommends off?
Run (OBS RPMs from `build-out/`, kernel 7.3.8.1-1.1, KMPs release 1.1):
`docker run --rm -v "$PWD/build-out/obs-kernel-7.3.8:/kernel:ro" -v "$PWD/build-out/obs-kmp:/kmp:ro" -v "$PWD/tests/kmp:/t:ro" opensuse/tumbleweed bash /t/conditional-require-test.sh`

| Case | Installed afterwards |
|---|---|
| meta alone | none of kernel-cachyos, the KMPs, xpadneo, xone, kernel-default |
| then `zypper in kernel-cachyos` | kernel-cachyos, xpadneo-kmp-cachyos, xone-kmp-cachyos, xpadneo, xone |
| kernel-cachyos alone | kernel-cachyos |
| then the meta | kernel-cachyos, both KMPs, xpadneo, xone |
| `zypper rm -D xpadneo-kmp-cachyos` (dry run) | would also remove the meta and xpadneo |

- The condition is evaluated in later transactions too: installing kernel-cachyos after the
  meta brings the KMPs, and the KMPs bring their userspace (their `Requires: <name> = <version>`).
- Without kernel-cachyos nothing is pulled, so the meta doesn't force our kernel.
- Removing a KMP takes the meta with it, as for any plain Requires.
- Not tested: `zypper dup` across a kernel-cachyos version change (a new KMP build per kernel).

## varanus-nvidia install test (2026-12-10)
`tests/varanus-nvidia/install-test.sh` (run command in its header): varanus-nvidia 0.1.0 from
`tools/local-build nvidia`, NVIDIA's Tumbleweed repo, kernel-cachyos 7.3.8.1-1.1 and
`nvidia-open-driver-G07-signed-kmp-cachyos` 620.85.02 (OBS release 1.1) from local copies,
`--no-recommends`.

| Order | NVIDIA userspace | KMP | kernel-default / -kmp-default | Checks |
|---|---|---|---|---|
| `together` (meta + kernel-cachyos) | 620.85.02 | `-kmp-cachyos` 620.85.02, vermagic `7.3.8-1-cachyos` | neither | 13/13 PASS |
| `kernel-first` | 620.85.02 | same | neither | 13/13 PASS |
| `both-kernels` (+ kernel-default) | 620.85.02 | same | kernel-default only, no `-kmp-default` | 14/14 PASS |
| `no-kernel` (stock Tumbleweed) | 620.73.04 | `-kmp-default` 620.73.04 | both | informational |

- What NVIDIA's packages pull with Recommends off (NVIDIA repo, 620.85.02-15.1):
  `nvidia-video-G07` requires `nvidia-gl-G07` (OpenGL, Vulkan ICD, NGX/DLSS, `libnvidia-api`,
  NVML) and `nvidia-common-G07`; its only Recommends is `switcheroo-control`. NVENC
  (`libnvidia-encode`), NVDEC (`libnvcuvid`) and `libcuda` are only in `nvidia-compute-G07`,
  which nothing requires; `nvidia-smi` is in `nvidia-compute-utils-G07`. Steam requires each
  `nvidia-*-G07-32bit` if the 64-bit package is installed.
- With kernel-default also installed, `-kmp-default`'s Supplements (`kernel-default and
  nvidia-open-driver-G07-signed-kmp-meta`) are ignored under `--no-recommends`, and our
  `-kmp-cachyos` satisfies the `-kmp-meta`.
- `no-kernel`: Tumbleweed's published `-kmp-default` is still 620.73.04, so zypper installed
  NVIDIA's 620.73.04 userspace to meet `nvidia-common-G07`'s `-kmp = <version>` require,
  and pulled kernel-default 7.3.7.
- Not tested: module loading with a GPU, the first-boot helper path.

## xone 0.6.0 on OBS (checked 2026-12-25)

xone 0.5.8 doesn't build on kernel-cachyos 7.4 (decisions.md "KMPs for kernel-cachyos"); 0.6.0
(2026-12-23) has the fix. Where OBS has it, read anonymously from
`api.opensuse.org/public/source/<prj>/xone/xone.spec` and `tools/tw osc search --package xone`:

| Project | xone |
|---------|------|
| `openSUSE:Factory` | 0.5.8 (revision 5) |
| `hardware` (Factory's devel project) | 0.5.8, no open request |
| `devel:microos:yuga:unstable` / `:testing` / `:stable` | 0.4.2 / 0.3+git2.bbf0dcc / same |
| `home:zs-ko:branches:hardware`, `home:dirkmueller:Factory` | 0.5.8 |

`home:Tobi_Peter:yuga:unstable` no longer exists (OBS "Project not found", its `.repo` URL
404); the yuga projects moved to `devel:microos:yuga:*`, which carry an older xone. No OBS
project builds 0.6.0, so there is no repo to take it from. It would not fit anyway: our KMP
must match Tumbleweed's userspace `xone` version (decisions.md "KMPs for kernel-cachyos").

## Kernel update with no matching KMP (2026-12-25)

Question (decisions.md "KMP install", changed 2026-12-25: controller KMPs installed by hand):
when kernel-cachyos updates to a version xone has no build for, does the old
`xone-kmp-cachyos` stay installed and usable on the previous kernel, and what does
`zypper purge-kernels` do with it? Run command in `tests/kmp/kernel-update-test.sh`'s header
(throwaway container, 1.5 min). Setup: OBS RPMs from `build-out/`, kernel-cachyos 7.3.8,
7.3.10 and 7.4.0 (`7.4.0.1-1.1`); xone and xpadneo KMPs for 7.3.8 and 7.3.10, xpadneo only
for 7.4.0 (xone 0.5.8 fails on 7.4); kernel-default installed as on Varanus; `--no-recommends`.
Each step swaps the repos for the next published state of `:Kernel`. OBS keeps a failed
package's last binaries published: on 2026-12-25 `:Kernel`'s repo had kernel-cachyos 7.4.0 and
`xone-kmp-cachyos-0.5.8_k7.3.10_1` (read from `download.opensuse.org`), so the 7.4.0 state
keeps the 7.3.10 xone KMP.

| Case | Result |
|---|---|
| `zypper in kernel-default kernel-cachyos xone-kmp-cachyos xpadneo-kmp-cachyos` (7.3.8) | KMPs and their userspace installed; `xone_dongle` in `updates/`, `modprobe -n` ok |
| `zypper dup` to 7.3.10 | new kernel and both new KMPs installed next to the old ones (multiversion) |
| `zypper dup` to 7.4.0, old xone KMP still published | exit 0, no question; new: kernel-cachyos 7.4.0 and its xpadneo KMP only; removed: none |
| after it | both old xone KMPs installed, `modprobe -n` ok on 7.3.8 and 7.3.10; 7.4.0 has no xone module and no `weak-updates` link; `zypper up` "Nothing to do" |
| dry-run `dup` to 7.4.0, old xone KMP orphaned (in no repo) | also installs Tumbleweed's `xone-kmp-default` (for kernel-default; meets `xone`'s `Requires: xone-kmp = 0.5.8`) |
| `purge-kernels`, running `7.4.0-1-cachyos` (the kernel's real uname) | nothing removed: "Running kernel ... Not installed! NOT removing any packages for flavor cachyos" |
| `purge-kernels`, running `7.4.0.1-1-cachyos` (a uname that matches the edition) | removes kernel-cachyos 7.3.8 with its xone and xpadneo KMPs; keeps 7.3.10 and 7.4.0 |
| then `multiversion.kernels = latest,running` (drop-in) | removes nothing: "xone ... should not be removed, skipping kernel-cachyos-7.3.10" |

- A kernel update with no matching controller KMP doesn't fail or ask, and the previous
  kernel keeps its KMP and module files. Whether the module loads after booting the previous
  kernel is not run here (no boot in a container); the same KMP builds loaded on their own
  kernel in a VM ("Module loading in a VM", 7.3.8). Inferred, not booted: it loads on 7.3.10.
- purge-kernels removes an old kernel together with that kernel's KMPs. It never removes the
  last kernel whose KMP provides `xone-kmp`: that would take the userspace `xone`, which is
  not a KMP, so libzypp skips the kernel. A hand-installed xone stays usable on that kernel
  until a new xone build arrives. Once one does, `zypper dup` installs it next to the others,
  as in the 7.3.10 step.
- The orphaned case pulls `xone-kmp-default`. On `:Release` the old KMP stays until a
  release replaces it (decisions.md "Release flow"), so users should not hit it.
- **Bug (all kernel-cachyos, not only xone):** with the default
  `multiversion.kernels = latest,latest-1,running`, purge-kernels never removes a kernel-cachyos
  while a kernel-cachyos is running. libzypp (`zypp/PurgeKernels.cc`, `setUnameR` and
  `versionMatch`, read 2026-12-25) turns uname `7.4.0-1-cachyos` into the edition `7.4.0-1`
  and compares it with each package's edition minus its build counter: `7.4.0.1-1.1` gives
  `7.4.0.1-1`, never equal. The `.1` is `cachy_rel` in `Version: %{kver}.%{cachy_rel}`
  (`kernel-cachyos.spec`). `varanus-base` requires `purge-kernels-service`, and the kernel
  scriptlets arm it (`/boot/do_purge_kernels`) on each kernel install, but old kernel-cachyos
  builds pile up. With kernel-default running, the cachyos flavor is not the running one and
  is purged normally (from the same source, not run).
- Test notes: a container sees the host's `uname -r` (`7.3.9-1-cachyos`), so the test
  preloads a `uname()` that reports `FAKE_UNAME_R`. A `zypp.conf.d` drop-in without a
  `[main]` header is ignored. A container also sees the host's `/sys`: without kernel-default
  installed, the orphaned `dup` also pulled kernel-default and packages with modalias
  Supplements for the host's AMD hardware (`ucode-amd`, `ryzen_smu-kmp-default`, Mesa).

## kernel-cachyos version fix (stub kernels, 2026-12-26)

Question (openspec/changes/fix-kernel-version, decisions.md "kernel-cachyos version"): with
`Version: %{kver}`, does `zypper purge-kernels` find the running kernel-cachyos and remove old
builds, and do updates still arrive? Run command in `tests/kernel-cachyos/purge-test.sh`'s header
(throwaway container, 30 s). Stub RPMs carry what libzypp's purge reads (`zypp/PurgeKernels.cc`
at libzypp 652e7dae04ad, read 2026-12-26): name, version, `Release: <checkin>.1`,
`multiversion(kernel)`, `kernel-uname-r`, the module directory; one stub KMP per kernel tied by
`Requires: kernel-uname-r` (real KMPs by `ksym()`). Default `multiversion.kernels`
(`latest,latest-1,running`). OBS restarts the checkin counter when `Version:` changes and counts
up within a version: `:Release` has `7.4.0.1-2.1`, `:Kernel` `7.4.0.5-1.1` (2026-12-26).

| Case | Result |
|---|---|
| 7.4.1, 7.4.2, 7.4.3 (new form); 7.4.3 runs | 7.4.1 removed with its KMP; 7.4.2, 7.4.3 stay |
| 7.4.1 to 7.4.4; 7.4.1 runs | 7.4.2 removed with its KMP; 7.4.1, 7.4.3, 7.4.4 stay |
| 7.4.0.4-2.1, 7.4.0.5-1.1 (old form), 7.4.1, 7.4.2; 7.4.2 runs | both 7.4.0.x removed; 7.4.1, 7.4.2 stay |
| 7.4.0.3-3.1, 7.4.0.4-2.1, 7.4.0.5-1.1 (old form only); 7.4.0.5 runs (`7.4.0-1-cachyos`) | nothing removed: "Not installed! NOT removing any packages for flavor cachyos" (the bug) |
| 7.4.1-1.1, 7.4.1-2.1 (CachyOS re-tag), 7.4.2; 7.4.2 runs | 7.4.1-1.1 removed; the two builds count as two kernels for `latest-1` |
| same three; 7.4.1-1.1 runs | nothing removed (running, latest-1, latest) |
| `zypper dup` and `zypper up`, 7.4.0.5-1.1 installed, 7.4.1-1.1 in the repo | exit 0, no question; 7.4.1 and its KMP installed next to 7.4.0.5 |
| `zypper up` and `zypper dup`, 7.4.1-1.1 installed, 7.4.1-2.1 in the repo | exit 0, no question; installed next to it, own uname |
| `zypper dup`, 7.4.0.3-1.1 installed, 7.4.0.5-1.1 in the repo (old form, same uname `7.4.0-1-cachyos`) | exit 8: "Detected 3 file conflicts"; nothing installed |
| `zypper versioncmp 7.4.0.5 7.4.1` | "7.4.0.5 is older than 7.4.1" |

- The new form fixes the purge: the running kernel is found, and old builds go with their KMPs
  as the spec says. Builds of the old form are removed by the same rules once a new-form
  kernel runs.
- Old form, second bug: a new `cachy_rel` is a new `Version:`, so OBS restarts the checkin at
  1 and two 7.4.0.x builds can share a uname, and the update fails on file conflicts. Users on
  `:Release` have `7.4.0.1-2.1` (`7.4.0-2-cachyos`, release-flow.md), so `7.4.0.5-1.1`
  (`7.4.0-1-cachyos`) installs. A further 7.4.0 re-tag before 7.4.1 would collide with
  `7.4.0.5-1.1`; the release test's update half (`zypper dup`) should then fail and hold the
  release (inferred, not run). The new form can't collide: a re-tag keeps `Version:`, so the
  checkin grows.
- Not covered by stubs: what libzypp reads from a real kernel RPM beyond these fields; the
  real 7.4.1 RPMs repeat the purge in `tests/kmp/kernel-update-test.sh` (change task 4.2).
