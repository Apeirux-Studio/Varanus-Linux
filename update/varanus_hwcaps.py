# SPDX-License-Identifier: MIT
"""Find the glibc-hwcaps copies (<pkg>-x86-64-vN) an installed system could use.

openspec/changes/add-hwcaps-tool/design.md D2 to D5, D9; docs/decisions.md "Optimized
library copies". Reads zypp's libsolv cache and the rpm database through python3-solv, so
it needs no zypp lock and can run while zypper holds it (the reminder plugin does).
"""

import configparser
import fnmatch
import glob
import os
import re
import subprocess
import sys

import solv

LDSO = os.environ.get("VARANUS_HWCAPS_LDSO", "/lib64/ld-linux-x86-64.so.2")
REPOS_D = "/etc/zypp/repos.d"
SOLV_CACHE = "/var/cache/zypp/solv"
LOCKS = "/etc/zypp/locks"
COPY_RE = re.compile(r"(.+)-x86-64-v(\d+)")
PATTERN = "patterns-glibc-hwcaps-x86_64_v%d"


def log(msg):
    print("varanus-hwcaps: " + msg, file=sys.stderr)


def debug(msg):
    if os.environ.get("VARANUS_HWCAPS_DEBUG"):
        log(msg)


# D4: the levels glibc itself would search, from the loader's --help.
def cpu_levels(text=None):
    """Levels N whose x86-64-vN line says "(supported, searched)"; empty if unknown."""
    if text is None:
        # Without GLIBC_TUNABLES: zypper sets glibc.cpu.hwcaps=-SSE4_1,... for the programs
        # it starts, the reminder plugin among them, which makes the loader report no level
        # (docs/research/hwcaps.md "Reminder"). The levels wanted are those of a normal run.
        env = {k: v for k, v in os.environ.items() if k != "GLIBC_TUNABLES"}
        try:
            text = subprocess.run([LDSO, "--help"], capture_output=True, text=True,
                                  env=env, timeout=5).stdout
        except (OSError, subprocess.SubprocessError):
            return set()
    levels, inside = set(), False
    for line in text.splitlines():
        if line.startswith("Subdirectories of glibc-hwcaps directories"):
            inside = True
            continue
        if inside:
            if not line.startswith("  "):
                break
            m = re.fullmatch(r"\s+x86-64-v(\d+) \(supported, searched\)", line)
            if m:
                levels.add(int(m.group(1)))
    return levels


# D5: locks as `zypper addlock` writes them.
def read_locks(path=LOCKS):
    """Matchers (callables on a name) for the package locks in zypp's locks file."""
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    except FileNotFoundError:
        return []
    except OSError as e:
        log("can't read %s: %s" % (path, e))
        return []
    matchers = []
    for block in re.split(r"\n\s*\n", text):
        keys = {}
        for line in block.splitlines():
            if line.startswith("#") or ":" not in line:
                continue
            k, v = line.split(":", 1)
            keys.setdefault(k.strip(), []).append(v.strip())
        if not keys:
            continue
        kind = keys.get("type", ["package"])[0]
        names = keys.get("solvable_name", [])
        mtype = keys.get("match_type", ["exact"])[0]
        if kind != "package" or not names or mtype not in ("exact", "glob", "substring",
                                                          "regex"):
            log("ignoring a lock this tool doesn't read: %s" % "; ".join(
                "%s: %s" % (k, ", ".join(v)) for k, v in keys.items()))
            continue
        # Absent means zypp's default, case-insensitive: matching more is the safe side.
        sensitive = keys.get("case_sensitive", ["off"])[0] == "on"
        for pat in names:
            matchers.append(_matcher(mtype, pat, sensitive))
    return matchers


def _matcher(mtype, pat, sensitive):
    fold = (lambda s: s) if sensitive else str.lower
    p = fold(pat)
    if mtype == "exact":
        return lambda n: fold(n) == p
    if mtype == "glob":
        return lambda n: fnmatch.fnmatchcase(fold(n), p)
    if mtype == "substring":
        return lambda n: p in fold(n)
    try:
        rx = re.compile(pat, 0 if sensitive else re.IGNORECASE)
    except re.error:
        log("ignoring a lock with a regex Python can't read: %s" % pat)
        return lambda n: False
    return lambda n: rx.search(n) is not None


def enabled_aliases(repos_d=REPOS_D):
    aliases = []
    for f in sorted(glob.glob(os.path.join(repos_d, "*.repo"))):
        c = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            c.read(f, encoding="utf-8")
        except configparser.Error as e:
            log("can't read %s: %s" % (f, e))
            continue
        for alias in c.sections():
            if c[alias].get("enabled", "0").strip() == "1":
                aliases.append(alias)
    return aliases


def load_pool(repos_d=REPOS_D, cache=SOLV_CACHE):
    pool = solv.Pool()
    pool.setarch()
    system = pool.add_repo("@System")
    # zypp's cache of the rpm database, as a reference: libsolv then reads only the
    # headers that changed since. Without it, it reads them all.
    ref = solv.xfopen(os.path.join(cache, "@System", "solv"))
    if ref is None or not system.add_rpmdb_reffp(ref):
        system.add_rpmdb()
    if ref is not None:
        ref.close()
    pool.installed = system
    for alias in enabled_aliases(repos_d):
        path = os.path.join(cache, alias, "solv")
        repo = pool.add_repo(alias)
        if not os.path.exists(path):
            debug("no cache for repo %s (not refreshed yet)" % alias)
        elif not repo.add_solv(path):
            log("can't read the cache of repo %s" % alias)
    pool.createwhatprovides()
    return pool


def find(levels, pool=None, locks=None):
    """D3. Returns (missing, locked): sorted lists of (copy name, version-release)."""
    if pool is None:
        pool = load_pool()
    if locks is None:
        locks = read_locks()
    installed = {}
    for s in pool.installed.solvables_iter():
        installed.setdefault(s.name, set()).add(s.evr)
    found = {}
    for s in pool.solvables_iter():
        if s.repo == pool.installed or s.arch in ("src", "nosrc"):
            continue
        m = COPY_RE.fullmatch(s.name)
        if not m or int(m.group(2)) not in levels or s.name in installed:
            continue
        base, level = m.group(1), int(m.group(2))
        # A copy is built with its library and Requires it at the same version-release;
        # one for another version would make zypper update the library too.
        if s.evr not in installed.get(base, ()):
            continue
        toks = set()
        for d in s.lookup_deparray(solv.SOLVABLE_SUPPLEMENTS):
            toks.update(re.split(r"[\s()]+", str(d)))
        if base not in toks or PATTERN % level not in toks:
            debug("%s looks like a copy but its Supplements don't say so; skipped" % s.name)
            continue
        found[s.name] = s.evr
    missing, locked = [], []
    for name, evr in sorted(found.items()):
        (locked if any(m(name) for m in locks) else missing).append((name, evr))
    return missing, locked


NO_LEVEL = ("can't tell which optimized levels this CPU supports (glibc's loader output "
            "not recognized); nothing to do")


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    usage = "usage: varanus-hwcaps [--names] | varanus-hwcaps install [--no-refresh] [-y]"
    if argv[:1] in (["-h"], ["--help"]):
        print(usage)
        print("Lists the CPU-optimized library copies (glibc-hwcaps) this system could use\n"
              "and doesn't have yet; 'install' installs them (as root).")
        return 0
    if argv[:1] == ["install"]:
        opts = argv[1:]
        if any(o not in ("--no-refresh", "-y", "--no-confirm") for o in opts):
            print(usage, file=sys.stderr)
            return 1
        return install(refresh="--no-refresh" not in opts,
                       confirm=not ({"-y", "--no-confirm"} & set(opts)))
    if argv not in ([], ["--names"]):
        print(usage, file=sys.stderr)
        return 1
    names_only = argv == ["--names"]
    levels = cpu_levels()
    if not levels:
        if not names_only:
            print(NO_LEVEL)
        return 0
    missing, locked = find(levels)
    if names_only:
        for name, _ in missing:
            print(name)
        return 0
    if missing:
        print("Optimized library copies this system could use (%d):" % len(missing))
        for name, evr in missing:
            print("  %s %s" % (name, evr))
        print("Install them with: sudo varanus-hwcaps install")
    else:
        print("No optimized library copies are missing.")
    if locked:
        print("Skipped, locked by zypper: " + ", ".join(n for n, _ in locked))
    return 0


def install(refresh=True, confirm=True):
    if os.geteuid() != 0:
        print("varanus-hwcaps install needs root: run it with sudo.", file=sys.stderr)
        return 1
    levels = cpu_levels()
    if not levels:
        print(NO_LEVEL)
        return 0
    if refresh:
        rc = subprocess.call(["zypper", "refresh"])
        if rc != 0:
            log("zypper refresh exited %d; using the repo data already there" % rc)
    missing, locked = find(levels)
    if locked:
        print("Skipped, locked by zypper: " + ", ".join(n for n, _ in locked))
    if not missing:
        print("No optimized library copies are missing.")
        return 0
    cmd = ["zypper", "install", "--no-recommends"] + ([] if confirm else ["--no-confirm"])
    cmd += ["%s = %s" % (n, evr) for n, evr in missing]
    return subprocess.call(cmd)


if __name__ == "__main__":
    sys.exit(main())
