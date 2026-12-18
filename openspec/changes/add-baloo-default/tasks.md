# Tasks

## 1. Facts first

- [x] 1.1 Extend `tests/baloo/test.sh` (design.md D4): the D3 vendor file with folders that don't exist (`balooctl6 config list` and the daemon run show no error); an index built with no vendor file, then the vendor file added and `baloo_file` started again: do `~/Games` files leave the index, and do existing content terms stay? Check where the Lutris, Heroic and Bottles packages Tumbleweed ships keep games by default (`tools/tw-pkg files`, their default config) and adjust D3 if a folder is wrong. Verify the results are in docs/research/baloo.md and `tools/check tests/baloo/ docs/` passes
- [x] 1.2 /decide: record "Baloo default" in docs/decisions.md (D1 to D3, user's choice of the list, 2026-12-18); verify `tools/check docs/`

## 2. Package

- [x] 2.1 `desktop-kde/baloofilerc` with the D2 keys and the D3 list; `varanus-desktop-kde-settings` installs it as `/usr/etc/xdg/baloofilerc` with a `%check` grep for both keys; `varanus-desktop-kde` 0.3.0 with a `.changes` entry. Verify `tools/local-build desktop-kde` (rpmlint clean)
- [x] 2.2 `tests/varanus-desktop-kde/install-test.sh`: the file is installed, and with the login profile's `XDG_CONFIG_DIRS`, `balooctl6 config list excludeFolders` shows `$HOME/Games/` and `contentIndexing` is no; a user's `~/.config/baloofilerc` with `only basic indexing=false` wins. Verify the install test passes against `build-out/`
- [x] 2.3 `tools/recommends-drift --local build-out/desktop-kde`; verify `review=0 stale=0`

## 3. Ship and VM

- [x] 3.1 VM (from `build-out/` packages, before pushing): in a Plasma session, `/proc/<baloo_file pid>/environ` has `XDG_CONFIG_DIRS` with `/usr/etc/xdg`, a file in `~/Games` is not indexed, one in `~/Documents` is found by name and not by a word inside it (`balooshow6 -x`, kf6-baloo-tools installed for the test). If `/usr/etc/xdg` is not read, switch to design.md D1's fallback and redo 2.1 and 2.2. Verify the results are in the research note
- [ ] 3.2 (user OK) Push; verify `varanus-desktop-kde` 0.3.0 builds and publishes in `:Core`
- [ ] 3.3 `tests/installer/agama-vm-test.sh`: in `desktop_check`, the 3.1 checks as the logged-in user. Verify a full VM install from the published repos passes with Secure Boot on and with `SECUREBOOT=0`
- [x] 3.4 VM by hand: in Plasma's File Search settings, turn content indexing on and remove `~/Games` from the excluded folders; verify the user's `~/.config/baloofilerc` gets both, a word inside a `~/Documents` file then finds it (new or edited files; older ones after `balooctl6 purge`, user's choice 2026-12-18), and `~/Games` files are indexed. Results in the research note

## 4. Docs

- [ ] 4.1 Fill each "Verified by:" in `specs/desktop-kde/spec.md`, or "not yet" with the reason; verify `openspec validate add-baloo-default --strict`
- [ ] 4.2 docs/research/baloo.md: results of tasks 1 and 3, and how a user turns content indexing back on; verify `tools/check docs/`
- [ ] 4.3 docs/system-config.md: tick the Baloo item; docs/roadmap.md: tick the Baloo follow-up; verify `tools/check docs/`
