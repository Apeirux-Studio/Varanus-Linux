# Tasks

## 1. The bump tool

- [x] 1.1 `tools/kernel-bump` (design.md D1, D2): when the new kernel version differs from the spec's `kver`, rewrite `Version: %{kver}.%{cachy_rel}` to `Version: %{kver}` and add a `review` reason naming `openspec/changes/fix-kernel-version`; header comment updated. Verify `tools/check tools/` is clean, and a run against a scratch copy of the repo (a `git worktree` in the scratchpad whose spec is set back to `kver` 7.3.10, `cachy_tag` cachyos-7.3.10-1) changes the `Version:` line and prints that `review` reason; a second run on the result changes no `Version:` line and gives no such reason
- [x] 1.2 `.github/workflows/kernel-bump.yml`: no code change expected (a non-empty `review` already opens a PR); check that the PR body lists the reason. Verify by reading the workflow against 1.1's output; `tools/check .github/` passes

## 2. Purge test with stub kernels

- [x] 2.1 New `tests/kernel-cachyos/purge-test.sh` (D3): stub `kernel-cachyos` RPMs in a throwaway Tumbleweed container (name, version form, `Release` `<checkin>.1`, `multiversion(kernel)`, `kernel-uname-r = <uname>`, `/usr/lib/modules/<uname>/`) and a stub `-kmp-cachyos` per kernel; `zypper purge-kernels` with a fake uname (the shim from `tests/kmp/kernel-update-test.sh`). Cases: the spec's three purge scenarios; the old form alone (7.4.0.4, 7.4.0.5 running: nothing removed, the bug); two builds of one version (record what `latest-1` does, design.md Open Question); `zypper dup` from 7.4.0.5 to 7.4.1 and from cachyos-7.4.1-1 to -2 (installed next to the old one, no question); `zypper versioncmp 7.4.0.5 7.4.1`. Verify the new-form cases pass and the old-form case shows the bug; record in docs/research/kmp.md under "kernel-cachyos version fix"; update the spec's "Verified by:" for the stub part

## 3. Land it

- [ ] 3.1 (user OK: commit and push to GitHub) Commit the tool, test and research note to `main`. Verify OBS starts no kernel-cachyos build (`tools/tw osc results home:johnny_swingdice:Varanus:Kernel kernel-cachyos` shows the same build as before)

## 4. The first new-version bump (waits for CachyOS 7.4.1 or later)

- [ ] 4.1 (user OK: merge the PR) The Action opens a PR for the first new kernel version with the `Version:` switch and 1.1's reason. Review the diff, merge. Verify `:Kernel` builds it: the RPM's version is the kernel version alone (`rpm -qp --qf '%{VERSION}-%{RELEASE}'`), its uname is `<kver>-<checkin>-cachyos`, and its `kernel-uname-r` provide matches the uname
- [ ] 4.2 Rerun `tests/kmp/kernel-update-test.sh` with the OBS RPMs of 7.4.0 and the new version (`tools/tw osc getbinaries`), with the real uname. Verify purge-kernels now finds the running kernel and removes per the spec; record in kmp.md; update the spec's "Verified by:"
- [ ] 4.3 The release run that releases it passes (`ci-vm-test.sh` boots the new kernel, KMPs load). Verify in the run's log; `zypper dup` from `:Release`'s 7.4.0.x to the new version in the update half, 0 fail
- [ ] 4.4 Docs: roadmap bug 8.1 marked fixed with the version; decisions.md "kernel-cachyos version" gets "Shipped <date>"; .claude/rules/kernel.md notes that `Version:` is `%{kver}` and `cachy_rel` lives only in `cachy_tag` and `.changes`. Verify `tools/check docs/ .claude/` passes

## Workflow follow-up

- Archive the change after 4.4 (`/opsx:archive`).
