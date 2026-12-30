# Tasks

## 1. Facts

- [x] 1.1 In a throwaway `opensuse/tumbleweed` container (as in `tests/packman/test.sh` d3):
  install the 23 codec packages, add Packman Essentials, disable `repo-oss`, then run D3's
  `zypper -n install --from packman ...`. Record the exit code, the exact `Problem:` and
  "nothing provides" lines, and that no package changed vendor (design.md "Context").
  Verify: the result is in docs/research/packman.md "Tumbleweed moves a library before
  Packman rebuilds", with the command.

## 2. Helper

- [x] 2.1 `firstboot/varanus_firstboot.py`: add `EXIT_PACKMAN_BEHIND = 10` with a comment.
  `firstboot/root`: in `classify()`, return it for the `install --from packman` step when a
  "nothing provides" capability is a shared library, with the reason naming it (design.md
  D1). Verify: `tools/check firstboot`.
- [x] 2.2 `firstboot/root` `codecs()`: wrap the `install --from packman` step; on `Failed`,
  if this run added the repo and no installed package has Packman's vendor, remove it, then
  re-raise (design.md D2). Verify: `tools/check firstboot`.
- [x] 2.3 `firstboot/varanus-firstboot`: `FALLBACK` and `ADVICE` entries for code 10
  (design.md D1). Verify: `tools/check firstboot`.
- [x] 2.4 `firstboot/varanus-firstboot.spec`: 0.1.3 to 0.1.4, `.changes` entry. Verify:
  `tools/check firstboot`, `tools/local-build firstboot`.

## 3. Tests

- [x] 3.1 `tests/varanus-firstboot/root-test.sh`: a case with `repo-oss` disabled before
  `root codecs` (task 1.1's setup): exit 10, the `!!` line names a library, no `packman`
  repo afterwards, no package changed vendor. Another with an existing `packman` alias and
  `repo-oss` disabled: the repo is still there. Then re-enable `repo-oss` for the cases
  after. Verify: root-test.sh passes with 0 fail on the local build.
- [x] 3.2 `tests/varanus-firstboot/ui-test.py`: code 10 with a reason line shows the library
  and "try again in a day or two"; code 10 with no reason line shows the fallback; code 5
  still shows "dependency problem" and "The log shows zypper's message". Verify: ui-test.py
  passes.
- [x] 3.3 `tests/varanus-firstboot/vm-test.sh` on the published ISO with the local 0.1.4
  (or `:Core`'s repos): the existing checks still pass, 0 fail.

## 4. Release (user OK for each)

- [ ] 4.1 Push, then `tools/tw osc results home:johnny_swingdice:Varanus:Core varanus-firstboot`.
  Verify: succeeded, 0.1.4.
- [ ] 4.2 Release run (`.github/workflows/release.yml`, dispatched). Verify:
  `varanus-firstboot` 0.1.4 in `:Release`. No ISO rebuild: it isn't in
  `images/agama-installer.kiwi`.

## 5. Docs

- [x] 5.1 docs/research/firstboot.md: test dates, commands, results (tasks 3.1 to 3.3). Set
  both specs' "Verified by:" lines to the tests and the note.
- [ ] 5.2 `docs/roadmap.md`: bump c done.
- [ ] 5.3 Archive the change (`/opsx:archive`).
