# Proposal

## Why

On 2026-12-26 a default install (add-heroic task 4.1, `agama-vm-test.sh`) finished without
Brave although Brave's server was up. The post script's vendor step (step 6a of
`installer/varanus-post.sh`) refreshes every repo of the target. Tumbleweed's `repo-oss`
failed to refresh: MirrorCache sent zypper to `mirror.siena.edu`, which did not yet have the
new snapshot's `appdata-icons.tar.gz` (`downloadcontent.opensuse.org` did). zypper skipped the
repo. Brave 1.101.68 needs `liberation-fonts`, which no Varanus package pulls in and only
`repo-oss` carries, so the install failed (exit 4). The post script makes one attempt, so a
mirror that is minutes or hours behind costs the user their browser
(docs/research/installer-app-selection.md "Task 4.1, first run"). Each new Tumbleweed
dependency Brave adds makes this more likely.

## What Changes

- Step 6a of `installer/varanus-post.sh` tries a vendor app's install again when the first try
  fails, so a short network or mirror fault no longer leaves the app out. The number of tries,
  the wait between them and the time limit come from design.md D2.
- Before it decides, an experiment answers what actually helps against a lagging mirror
  (design.md D1): whether the target has Tumbleweed metadata from Agama's install that zypper
  could use, whether zypper uses old metadata when a refresh fails, and whether a later try
  can land on another mirror. Picked after it (design.md D3, user's choice): Brave's
  installer choice requires Brave's dependencies from Tumbleweed (`ca-certificates`,
  `liberation-fonts`, `wget`, `xdg-utils`, task 2.2), so
  Agama's own install brings them and Brave's later install needs only Brave's repo; each
  retry fetches a fresh mirror list (design.md D2).
- The post log says how many tries it took. After the last failed try the result is the same
  as today: repo and keys kept, the notice that names `sudo zypper install brave-browser`.
- `tests/installer/vendor-post-test.sh` gets a mode in which a Tumbleweed repo of the target
  fails to refresh while Brave's server is up.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `vendor-repos`: "A vendor repo never blocks the install" gains the rule that a vendor app's
  install is tried again when it fails, and a scenario for a Tumbleweed repo that fails to
  refresh while the vendor's server is up.

## Impact

- Packages: `patterns-varanus` (`patterns-varanus-brave` requires Brave's Tumbleweed
  dependencies, design.md D3) and `varanus-installer` (`installer/varanus-post.sh`, `.changes`), built in
  `home:johnny_swingdice:Varanus:Core`, released to `:Release`; the ISO in `:Images` carries it
  after the next `tools/push-images`.
- Tests: `tests/installer/vendor-post-test.sh` (new mode), `tests/installer/agama-vm-test.sh`
  (reads the new post log line), plus an experiment script under `tests/installer/`.
- Install time: no change when the first try works. When it fails, each extra try adds its
  wait plus zypper's own time, capped by D2's limit.
- docs/decisions.md entries relied on: "Brave install" (the post script installs Brave after
  the install), "Vendor repos" (a vendor never blocks the install; repo and keys kept on
  failure). "Brave install" gets a line on the retry; if D3 picks a fallback that changes what
  the marker pattern requires, that entry changes too (via /decide, user's choice).
- Tools: `tools/vendor-keys-check` (and `vendor-keys.yml`'s issue) also reports a Brave
  dependency from Tumbleweed that the marker lacks.
- D3 picked 2026-12-26 (user's choice): decisions.md "Brave install" changed (the marker now
  requires Brave's Tumbleweed dependencies), "Vendor repos" gained the retry.
- No change to Agama's product file or the profile.
