#!/bin/bash
# SPDX-License-Identifier: MIT
# tools/obs-release against a stand-in OBS (tests/release/obs-stub.py), add-release-flow task 3.2:
# settled and differs, nothing new, one package scheduled, one failed, a dirty repository,
# a mixed candidate, an orphan, release calls with the token (and a refused one), and the
# token string never in the tool's output. Task 8.4: an optional controller KMP (xone,
# xpadneo in :Kernel) that failed or is unsettled holds nothing, named as "left".
# Usage: tests/release/obs-release-test.sh   (no network, no VM; a few seconds)
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

D=$(mktemp -d); PORT=${PORT:-8197}
TOKEN=tok-$RANDOM$RANDOM-secret
tests/release/obs-stub.py "$D/state.json" "$PORT" & srv=$!
trap 'kill $srv 2>/dev/null; rm -rf "$D"' EXIT
export OBS_API=http://127.0.0.1:$PORT
for _ in $(seq 50); do grep -q ":$PORT " <<<"$(ss -ltn)" && break; sleep 0.1; done
: > "$D/all.out"
# rel <command...>: tools/obs-release; its stdout and stderr in $out, its exit code in $rc.
rel() { out=$(tools/obs-release "$@" 2>&1); rc=$?; printf '%s\n' "$out" >> "$D/all.out"; }

# case <name>: write the stub's state. The base case: three build projects, all published and
# succeeded; :Testing and :Release hold the same RPMs. Each case changes one thing.
case_() {
  python3 -I - "$1" "$TOKEN" > "$D/state.json" <<'EOF'
import json, sys
case, token = sys.argv[1:3]
P = "home:johnny_swingdice:Varanus"
def prj(pkgs, code="succeeded"):
    return {"state": "published", "dirty": False,
            "pkgs": {p: {"code": code, "rpms": r} for p, r in pkgs.items()}}
core = {"varanus-base": ["varanus-base-0.9.0-1.1.x86_64_v3.rpm"],
        "varanus-release": ["varanus-release-20261223-2.1.noarch.rpm"]}
gaming = {"ananicy-cpp": ["ananicy-cpp-1.1-1.1.x86_64_v3.rpm", "ananicy-cpp-debuginfo-1.1-1.1.x86_64_v3.rpm"]}
kernel = {"kernel-cachyos": ["kernel-cachyos-7.3.8.1-1.9.x86_64.rpm"],
          "nvidia-off": []}
s = {"token": token, "build": {
    f"{P}:Core": prj(core), f"{P}:Gaming": prj(gaming), f"{P}:Kernel": prj(kernel)}}
s["build"][f"{P}:Kernel"]["pkgs"]["nvidia-off"]["code"] = "disabled"
released = {**core, **gaming, "kernel-cachyos": kernel["kernel-cachyos"]}
for t in ("Testing", "Release"):
    s["build"][f"{P}:{t}"] = prj(released, code=None)
B = s["build"]
if case == "differs":      # a new varanus-base build, not yet in :Testing or :Release
    B[f"{P}:Core"]["pkgs"]["varanus-base"]["rpms"] = ["varanus-base-0.9.0-1.2.x86_64_v3.rpm"]
elif case == "tested":     # it reached :Testing, not :Release
    B[f"{P}:Core"]["pkgs"]["varanus-base"]["rpms"] = ["varanus-base-0.9.0-1.2.x86_64_v3.rpm"]
    B[f"{P}:Testing"]["pkgs"]["varanus-base"]["rpms"] = ["varanus-base-0.9.0-1.2.x86_64_v3.rpm"]
elif case == "scheduled":
    B[f"{P}:Gaming"]["pkgs"]["ananicy-cpp"]["code"] = "scheduled"
elif case == "failed":
    B[f"{P}:Kernel"]["pkgs"]["kernel-cachyos"]["code"] = "failed"
elif case == "dirty":
    B[f"{P}:Core"]["dirty"] = True
elif case == "building":   # repository not published yet
    B[f"{P}:Testing"]["state"] = "building"
elif case == "mixed":      # :Testing got an older ananicy-cpp
    B[f"{P}:Testing"]["pkgs"]["ananicy-cpp"]["rpms"] = ["ananicy-cpp-1.0-1.1.x86_64_v3.rpm"]
elif case == "new":        # a package :Testing and :Release don't have yet
    B[f"{P}:Gaming"]["pkgs"]["lact"] = {"code": "succeeded", "rpms": ["lact-0.8-1.1.x86_64_v3.rpm"]}
elif case == "orphan":     # removed from :Gaming, still in :Release
    B[f"{P}:Release"]["pkgs"]["old-tool"] = {"rpms": ["old-tool-1-1.1.noarch.rpm"]}
elif case.startswith("opt"):
    # xone in :Kernel, released before as its 7.3.8 build. The stub lists no binaries for the
    # failed build (unverified what OBS lists then; the tool skips it either way).
    old = ["xone-kmp-cachyos-0.5.8_k7.3.8_1-1.1.x86_64.rpm"]
    for t in ("Testing", "Release"):
        B[f"{P}:{t}"]["pkgs"]["xone"] = {"rpms": old}
    B[f"{P}:Kernel"]["pkgs"]["xone"] = {"code": "failed", "rpms": []}
    if case == "optfail":      # xone failed, varanus-base has a new build
        B[f"{P}:Core"]["pkgs"]["varanus-base"]["rpms"] = ["varanus-base-0.9.0-1.2.x86_64_v3.rpm"]
    elif case == "opthold":    # xone failed and kernel-cachyos is scheduled: the kernel holds
        B[f"{P}:Kernel"]["pkgs"]["kernel-cachyos"]["code"] = "scheduled"
    elif case == "optblocked":  # xone waits on the kernel's new build: not settled, left out
        B[f"{P}:Kernel"]["pkgs"]["xone"]["code"] = "blocked"
    elif case == "optnew":     # xone built for the new kernel: released like any package
        B[f"{P}:Kernel"]["pkgs"]["xone"] = {"code": "succeeded",
                                           "rpms": ["xone-kmp-cachyos-0.6.0_k7.4.0_1-1.1.x86_64.rpm"]}
json.dump(s, sys.stdout)
EOF
}

echo "== status"
case_ same; rel status
[ "$rc" = 0 ] && [ -z "$out" ] && ok "nothing new: exit 0, no line" || bad "nothing new: exit $rc: $out"
case_ differs; rel status
[ "$rc" = 0 ] && [ "$out" = $'testing Core varanus-base\nrelease Core varanus-base' ] \
  && ok "settled and differs: varanus-base for :Testing and :Release" || bad "differs: exit $rc: $out"
case_ tested; rel status
[ "$rc" = 0 ] && [ "$out" = "release Core varanus-base" ] && ok "in :Testing, not :Release: only the release line" \
  || bad "tested: exit $rc: $out"
case_ new; rel status
[ "$rc" = 0 ] && [ "$out" = $'testing Gaming lact\nrelease Gaming lact' ] && ok "a new package: listed for both" \
  || bad "new: exit $rc: $out"
case_ scheduled; rel status
[ "$rc" = 3 ] && [ "$out" = "unsettled Gaming ananicy-cpp scheduled" ] && ok "one package scheduled: exit 3, named" \
  || bad "scheduled: exit $rc: $out"
case_ failed; rel status
[ "$rc" = 3 ] && [ "$out" = "unsettled Kernel kernel-cachyos failed" ] && ok "one package failed: exit 3, named" \
  || bad "failed: exit $rc: $out"
case_ dirty; rel status
[ "$rc" = 3 ] && [ "$out" = "unsettled Core - published dirty" ] && ok "a dirty repository: exit 3" \
  || bad "dirty: exit $rc: $out"

case_ optfail; rel status
[ "$rc" = 0 ] && [ "$out" = $'left Kernel xone failed\ntesting Core varanus-base\nrelease Core varanus-base' ] \
  && ok "optional xone failed: exit 0, named as left, varanus-base still listed" || bad "optfail: exit $rc: $out"
case_ optblocked; rel status
[ "$rc" = 0 ] && [ "$out" = "left Kernel xone blocked" ] && ok "optional xone blocked: exit 0, left, nothing else" \
  || bad "optblocked: exit $rc: $out"
case_ opthold; rel status
[ "$rc" = 3 ] && [ "$out" = $'unsettled Kernel kernel-cachyos scheduled\nleft Kernel xone failed' ] \
  && ok "optional xone failed, kernel-cachyos scheduled: exit 3, the kernel holds" || bad "opthold: exit $rc: $out"
case_ optnew; rel status
[ "$rc" = 0 ] && [ "$out" = $'testing Kernel xone\nrelease Kernel xone' ] \
  && ok "optional xone built: listed for both, no left line" || bad "optnew: exit $rc: $out"

echo "== same"
case_ same; rel same Core Gaming Kernel Testing
[ "$rc" = 0 ] && [ -z "$out" ] && ok "build projects = :Testing (a disabled package skipped)" || bad "same: exit $rc: $out"
case_ mixed; rel same Core Gaming Kernel Testing
[ "$rc" = 2 ] && [ "$out" = "differs Gaming ananicy-cpp" ] && ok "a mixed candidate: exit 2, named" \
  || bad "mixed: exit $rc: $out"
case_ tested; rel same Testing Release
[ "$rc" = 2 ] && [ "$out" = "differs Testing varanus-base" ] && ok ":Testing vs :Release: varanus-base differs" \
  || bad "Testing vs Release: exit $rc: $out"

case_ optfail; rel same Kernel Testing
[ "$rc" = 0 ] && [ -z "$out" ] && ok "a left-out xone is no mixed candidate (same skips it)" || bad "same optfail: exit $rc: $out"
case_ optfail; rel list Kernel
[ "$rc" = 0 ] && [ "$out" = "kernel-cachyos kernel-cachyos-7.3.8.1-1.9.x86_64.rpm" ] && ok "list skips a left-out xone" \
  || bad "list optfail: exit $rc: $out"
case_ optnew; rel same Kernel Testing
[ "$rc" = 2 ] && [ "$out" = "differs Kernel xone" ] && ok "a built xone is compared like any package" \
  || bad "same optnew: exit $rc: $out"
case_ same; rel list Kernel
[ "$rc" = 0 ] && [ "$out" = "kernel-cachyos kernel-cachyos-7.3.8.1-1.9.x86_64.rpm" ] && ok "list: package and RPM, no src.rpm or logs" \
  || bad "list: exit $rc: $out"

echo "== wait-published, orphans"
case_ same; rel wait-published Testing
[ "$rc" = 0 ] && [ "$out" = "published Testing" ] && ok "wait-published: published" || bad "wait-published: exit $rc: $out"
case_ building; rel --timeout 0 wait-published Testing
[ "$rc" = 3 ] && [ "$out" = "unsettled Testing - building" ] && ok "wait-published timeout: exit 3" || bad "timeout: exit $rc: $out"
case_ orphan; rel orphans
[ "$rc" = 0 ] && [ "$out" = "orphan Release old-tool" ] && ok "orphans: old-tool in :Release" || bad "orphans: exit $rc: $out"

echo "== release"
case_ differs; rm -f "$D/state.json.calls"
OBS_RELEASE_TOKEN=$TOKEN rel release Core varanus-base varanus-release
[ "$rc" = 0 ] && [ "$out" = $'released Core varanus-base\nreleased Core varanus-release' ] && ok "two calls answered ok" \
  || bad "release: exit $rc: $out"
want="$(printf '%s\n' "home:johnny_swingdice:Varanus:Core varanus-base ok" "home:johnny_swingdice:Varanus:Core varanus-release ok")"
[ "$(cat "$D/state.json.calls")" = "$want" ] && ok "one POST per package, with the token" \
  || bad "calls: $(tr '\n' ';' < "$D/state.json.calls")"
rm -f "$D/state.json.calls"
OBS_RELEASE_TOKEN=wrong-$TOKEN rel release Testing varanus-base
[ "$rc" = 1 ] && grep -q 'HTTP 403: No valid token found' <<<"$out" && ok "a refused token: exit 1, OBS's answer shown" \
  || bad "refused: exit $rc: $out"
OBS_RELEASE_TOKEN='' rel release Testing varanus-base
[ "$rc" = 1 ] && [ "$(wc -l < "$D/state.json.calls")" = 1 ] && ok "no token: exit 1, no call" || bad "no token: exit $rc: $out"
grep -qF "$TOKEN" "$D/all.out" && bad "the token string is in the tool's output" || ok "the token string never in the output ($(wc -l < "$D/all.out") lines)"

echo "fails: $fails"
exit "$fails"
