#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""PreToolUse(Bash) guard for Varanus.

deny: build/packaging tools run on the host (they belong in tools/tw), zypper and rpm
      on the host unless the call only reads (decisions.md "Host package queries"),
      force pushes, blanket staging (git add -A / commit -a).
ask:  anything that writes to OBS or GitHub, and destructive local git ops.
Everything else falls through to the normal permission flow.
"""
import json
import re
import shlex
import sys

CONTAINER_ONLY = {"osc", "obs-build", "build", "rpmbuild", "rpmlint",
                  "spec-cleaner", "kiwi-ng", "kiwi", "quilt", "rpmdev-bumpspec"}
WRAPPERS = {"sudo", "env", "time", "nice", "ionice", "exec", "command", "nohup", "xargs"}

# The host runs Varanus (2026-12-28): zypper and rpm may query it, never change it.
ZYPPER_READ = {"search", "se", "info", "if", "what-provides", "wp", "repos", "lr", "services",
               "ls", "packages", "pa", "patterns", "pt", "products", "pd", "patches", "lp",
               "list-patches", "pch", "list-updates", "lu", "patch-check", "pchk", "locks", "ll",
               "versioncmp", "vcmp", "targetos", "tos", "licenses", "needs-rebooting", "ps",
               "search-packages", "help", "lifecycle"}
ZYPPER_ARG_OPTS = {"--root", "-R", "--config", "-c", "--reposd-dir", "-D", "--cache-dir", "-C",
                   "--raw-cache-dir", "--solv-cache-dir", "--pkg-cache-dir", "--plus-repo", "-p",
                   "--plus-content", "--userdata"}
RPM_WRITE_LONG = {"--install", "--upgrade", "--freshen", "--erase", "--reinstall", "--import",
                  "--initdb", "--rebuilddb", "--setperms", "--setugids", "--restore",
                  "--addsign", "--resign", "--delsign", "--delete", "--rebuild"}


def zypper_reads(args: list[str]) -> bool:
    """True if a zypper call only reads: a query subcommand, or only --help/--version."""
    i = 0
    while i < len(args) and args[i].startswith("-"):
        if args[i] in {"-h", "--help", "-V", "--version"}:
            return True
        i += 2 if args[i] in ZYPPER_ARG_OPTS else 1
    return i < len(args) and args[i] in ZYPPER_READ


def rpm_writes(args: list[str]) -> bool:
    """True if an rpm, rpmkeys or rpmdb call installs, removes, imports or rebuilds."""
    for a in args:
        if a == "--":
            break
        if a.split("=", 1)[0] in RPM_WRITE_LONG:
            return True
        if re.fullmatch(r"-[iUFe]\w*", a):
            return True
    return False

OSC_WRITE = re.compile(
    r"\bosc\s+(?:-\S+\s+)*(commit|ci|checkin|sr|submitreq|submitrequest|createrequest|creq|"
    r"rq|request|review|rdelete|rremove|release|copypac|linkpac|aggregatepac|branch|bco|"
    r"getpac|token|setlinkrev|undelete|wipebinaries|deleterequest|dr|maintainer\s+-[AD]|"
    r"meta\b[^|;&]*\s(-F|--file|-e|--edit|--set|--delete|-a|--add))\b")
GH_WRITE = re.compile(
    r"\bgh\s+(repo\s+(edit|delete|create|rename|archive|fork)|release\s+(create|edit|delete|upload)|"
    r"pr\s+(create|merge|close|edit|comment|review)|issue\s+(create|close|edit|comment|delete)|"
    r"secret|variable|workflow\s+(run|enable|disable)|auth\s|run\s+(rerun|cancel|delete)|"
    r"api\b[^|;&]*\s(-X\s*(POST|PUT|PATCH|DELETE)|--method\s+(POST|PUT|PATCH|DELETE)|-f\s|-F\s|--field|--raw-field|--input))")
DESTRUCTIVE_GIT = re.compile(
    r"\bgit\s+(reset\s+--hard|clean\s+-\w*f|checkout\s+--\s+\.|restore\s+(--\S+\s+)*\.(\s|$)|"
    r"branch\s+-D|stash\s+(drop|clear)|filter-branch|rebase)\b")


def decide(decision: str, reason: str) -> None:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": decision,
        "permissionDecisionReason": reason}}))
    sys.exit(0)


def segments(cmd: str) -> list[list[str]]:
    """Split into simple commands on ; && || | & and newlines, respecting quotes."""
    lex = shlex.shlex(cmd.replace("\n", " ; "), posix=True, punctuation_chars=";&|")
    lex.whitespace_split = True
    segs, cur = [], []
    try:
        for tok in lex:
            if tok and set(tok) <= set(";&|"):
                segs.append(cur)
                cur = []
            else:
                cur.append(tok)
    except ValueError:  # unbalanced quotes: fall back to whitespace split
        return [cmd.split()]
    segs.append(cur)
    return [s for s in segs if s]


def head(seg: list[str]) -> tuple[str, list[str]]:
    i = 0
    while i < len(seg) and (re.match(r"^\w+=", seg[i]) or seg[i] in WRAPPERS or
                           (i > 0 and seg[i - 1] in WRAPPERS and seg[i].startswith("-"))):
        i += 1
    if i >= len(seg):
        return "", []
    return seg[i].rsplit("/", 1)[-1], seg[i + 1:]


def main() -> None:
    data = json.load(sys.stdin)
    cmd = data.get("tool_input", {}).get("command", "")
    if not cmd:
        return

    for seg in segments(cmd):
        name, args = head(seg)
        if name in {"tw", "docker", "podman"}:
            continue  # inner commands run in a container; write-checks below still apply
        if name == "zypper":
            if "sudo" not in seg and zypper_reads(args):
                continue
            decide("deny", "On the host, zypper may only query (search, info, what-provides, repos, "
                           "packages, list-updates ...), without sudo. Anything that changes a system "
                           "runs in `tools/tw` or a throwaway container (/experiment), or is the user's "
                           "to run. For what stock Tumbleweed ships, use `tools/tw-pkg`.")
        if name in {"rpm", "rpmkeys", "rpmdb"} and rpm_writes(args):
            decide("deny", f"On the host, `{name}` may only query (-q, -V, --checksig). Installing, "
                           "removing, importing keys or rebuilding the database runs in `tools/tw` or "
                           "a throwaway container, or is the user's to run.")
        if name in CONTAINER_ONLY:
            decide("deny", f"`{name}` must run in the Tumbleweed tools container so results "
                           f"match OBS: use `tools/tw {name} ...` (see the /osc skill).")
        if name == "git" and args:
            sub, rest = args[0], args[1:]
            if sub == "push" and any(a in {"-f", "--force", "--force-with-lease"} or a.startswith(("+", "--force"))
                                     for a in rest):
                decide("deny", "Force-push is not allowed from Claude. Ask the user to do it if truly needed.")
            if sub == "add" and any(a in {"-A", "--all", ".", ":/", "-u", "--update"} for a in rest):
                decide("deny", "Stage files by name (git add <paths>), not wholesale, so nothing "
                               "unrelated, generated or secret gets committed.")
            if sub == "commit" and any(re.fullmatch(r"-[a-zA-Z]*a[a-zA-Z]*", a) or a == "--all" for a in rest):
                decide("deny", "Don't use git commit -a; stage files by name first.")

    if OSC_WRITE.search(cmd):
        decide("ask", "This writes to build.opensuse.org (public, visible to others). Confirm with the user.")
    if GH_WRITE.search(cmd):
        decide("ask", "This changes state on GitHub. Confirm with the user.")
    if DESTRUCTIVE_GIT.search(cmd):
        decide("ask", "Destructive or history-rewriting git operation. Confirm with the user.")


if __name__ == "__main__":
    main()
