# Tasks

## 1. Experiment

- [x] 1.1 `tests/installer/vendor-fallback-exp.sh` (design.md D1 a, c): in a throwaway Tumbleweed container, a local HTTP server serves a copy of a small repo whose `repomd.xml` names a missing file; record whether `zypper -n install` drops the repo or uses its old cache, the exit code, and whether a second refresh with two mirrors tries the other one. Verify the script runs twice with the same results; record in docs/research/installer-app-selection.md "Vendor install retry"
- [x] 1.2 D1 (b): on a kept `agama-vm-test.sh` disk (or in a run with `KEEP=1`), list `/var/cache/zypp/raw` and `/var/cache/zypp/solv` of the target as the post script sees it, and the repo aliases. Verify the note says which Tumbleweed aliases have metadata after Agama's install. With `MIRROR=1` the test's `test-mirror` post script (run before varanus-post) now logs the target's `raw`/`solv` entries with mtimes and `zypper lr -u -E` to `$W/test-mirror.log`
- [x] 1.3 Pick D3 from 1.1 and 1.2; if the pick changes what a marker pattern requires, record it with /decide (user's choice) before 2.2. Verify design.md D3 names the pick and why

## 2. The post script

- [ ] 2.1 `varanus-installer` next version: step 6a retries a failed vendor install as design.md D2 says (3 tries, 60 s apart, the target's Tumbleweed `mirrorlist` caches removed before each retry), logs each try, and keeps today's failure path after the last one; `.changes` entry. Verify `tools/local-build installer` builds, rpmlint is clean, `tools/check installer/` passes
- [ ] 2.2 D3: `patterns-varanus` next version, `patterns-varanus-brave` `Requires: liberation-fonts` (Brave's Tumbleweed dependencies, from `brave-browser`'s Requires); `tools/vendor-keys-check` fails when the newest `brave-browser` requires a Tumbleweed package the marker lacks (a test case for both outcomes). Verify `tools/local-build patterns`, rpmlint, `tools/check patterns/ tools/`

## 3. Tests

- [ ] 3.1 `tests/installer/vendor-post-test.sh` mode `twfail`: Brave picked, Brave's server up, one Tumbleweed repo of the target fails to refresh (the 1.1 stand-in). Verify Brave is installed (its Tumbleweed dependencies already in the target, per D3), the post log shows the tries and the removed mirror lists, and the existing modes still pass; `unreachable` shows 3 tries and the same notice
- [ ] 3.2 `tests/installer/agama-vm-test.sh` prints the post log's try lines. Verify `tools/check tests/installer/` is clean

## 4. VM install

- [ ] 4.1 `MIRROR=1 LOCAL_RPMS=build-out/installer tests/installer/agama-vm-test.sh`, Secure Boot on, and `BRAVE=unreachable`. Verify 0 fail in both, the unreachable run shows 3 tries before the notice, and update the spec's "Verified by:"

## 5. Shipping

- [ ] 5.1 (user OK: push) Push; `varanus-installer` builds in `:Core` and the next `release.yml` run releases it. Verify `osc results` and the run's summary
- [ ] 5.2 (user OK: `tools/push-images`) Rebuild the ISO. Verify the published ISO's `varanus-post.sh` has the retry

## Workflow follow-up

- Archive the change once 4.1 and 5.x are done (`/opsx:archive`).
