#!/bin/bash
# SPDX-License-Identifier: MIT
# Tiling desktop bake-off, step 0 (docs/research/tiling-desktop.md "Source survey"): which
# gaming-relevant Wayland protocols each candidate compositor's source registers.
# Shallow-clones each project into DIR (default: a new temp dir), then counts the source
# files that name each protocol. A count of 0 means the protocol isn't in the source; a
# non-zero count needs the handler check that follows the table (a word like "tearing" can
# be a comment). Prints the commit of each clone.
#   tests/tiling/source-survey.sh [DIR]
# Network: github.com, invent.kde.org, gitlab.com. Takes about 2 minutes.
set -uo pipefail

dir=${1:-$(mktemp -d)}
mkdir -p "$dir" && cd "$dir" || exit 1

repos=(
  "kwin https://invent.kde.org/plasma/kwin.git src"
  "Hyprland https://github.com/hyprwm/Hyprland src"
  "umbriel https://github.com/noctalia-dev/umbriel src"
  "cosmic-comp https://github.com/pop-os/cosmic-comp src"
  "niri https://github.com/niri-wm/niri src"
)

for r in "${repos[@]}"; do
  read -r name url _ <<<"$r"
  [ -d "$name" ] || git clone -q --depth 1 "$url" "$name" || echo "clone failed: $name"
done

# label|extended regex (case-sensitive unless the regex says otherwise)
checks=(
  "tearing-control|[Tt]earing[_ ]?[Cc]ontrol|tearingcontrol|tearing_control"
  "color-management|[Cc]olor[_]?[Mm]anage(r|ment)|colormanagement|wp_color_manager"
  "drm-syncobj (explicit sync)|[Ss]yncobj"
  "fifo-v1|[Ff]ifo(_v1|V1|\\.cpp|\\.hpp)|fifo_v1"
  "commit-timing|[Cc]ommit_?[Tt]iming"
  "VRR / adaptive sync|[Aa]daptive_?[Ss]ync|\\bvrr\\b|\\bVRR\\b"
  "direct scanout|[Ss]canout"
  "ext-workspace|ext_workspace|ExtWorkspace"
  "layer-shell|[Ll]ayer_?[Ss]hell"
)

printf '%-28s' "protocol"
for r in "${repos[@]}"; do read -r name _ <<<"$r"; printf '%-13s' "$name"; done
echo
for c in "${checks[@]}"; do
  label=${c%%|*}; re=${c#*|}
  printf '%-28s' "$label"
  for r in "${repos[@]}"; do
    read -r name _ sub <<<"$r"
    n=$(grep -rlE "$re" "$name/$sub" 2>/dev/null | wc -l)
    printf '%-13s' "$n"
  done
  echo
done

echo
echo "== handler files (the protocol is registered, not just named)"
have() { for f in "$@"; do [ -e "$f" ] && echo "${f%%/*}: ${f##*/}"; done; }
have kwin/src/wayland/{tearingcontrol,colormanagement,linux_drm_syncobj,fifo,commit_timing,layershell}_v1.cpp
have Hyprland/src/protocols/{TearingControl,ColorManagement,DRMSyncobj,Fifo,CommitTiming,LayerShell,ExtWorkspace}.cpp
grep -rhoE 'wlr_(tearing_control_manager|linux_drm_syncobj_manager|ext_workspace_manager|layer_shell)_v1_create' umbriel/src 2>/dev/null | sort -u | sed 's/^/umbriel: /'
grep -rhoE '"wp_color_manager_v1"' umbriel/src 2>/dev/null | sort -u | sed 's/^/umbriel: /'
have cosmic-comp/src/wayland/handlers/{drm_syncobj,layer_shell,workspace}.rs
grep -rhoE '(DrmSyncobj|ExtWorkspaceManager|WlrLayerShell)State::new' niri/src 2>/dev/null | sort -u | sed 's/^/niri: /'

echo
echo "== commits"
for r in "${repos[@]}"; do
  read -r name _ <<<"$r"
  echo "$name $(git -C "$name" rev-parse --short=12 HEAD 2>/dev/null) $(git -C "$name" log -1 --format=%cs 2>/dev/null)"
done
echo "clones in $dir"
