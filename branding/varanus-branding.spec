#
# spec file for package varanus-branding
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define plytheme %{_datadir}/plymouth/themes/varanus
%define grubtheme %{_datadir}/grub2/themes/varanus
Name:           varanus-branding
Version:        0.1.0
Release:        0
Summary:        Varanus OS boot splash, boot menu, wallpapers and logos
# The scripts and theme files are MIT; the artwork is CC-BY-SA-4.0
# (docs/decisions.md "Branding art"). The splash's keyboard layout sheet is Plymouth's
# (GPL-2.0-or-later), see plymouth-branding-varanus.
License:        MIT AND CC-BY-SA-4.0 AND GPL-2.0-or-later
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        CC-BY-SA-4.0.txt
Source2:        plymouthd.defaults
Source3:        varanus.plymouth
Source4:        theme.txt
Source5:        activate-theme
Source6:        wallpaper-metadata.json
Source99:       varanus-branding-rpmlintrc
# art/ (a folder, so no Source tag): the layers and branding/art/render, which makes every
# PNG at build time (openspec/changes/add-branding/design.md D2). OBS's scm bridge packs it
# as art.obscpio and obs-build unpacks it into the sources, then deletes it (obs-scm-bridge
# cpio_directories, obs-build's build); tools/local-build does the same. So the source RPM
# lacks it: rebuild from git or OBS, not from the source RPM.
# fdupes: hardlinks the same images (the two icon names share the mark at 16 to 48 px
# and scalable; the first animation frame is the first throbber frame).
# file: %%check reads each image's size and color type.
BuildRequires:  fdupes
BuildRequires:  file
# render is bash and awk (gawk), drawing with rsvg-convert only.
BuildRequires:  gawk
# Owns the icon directories, for the build's file list check.
BuildRequires:  hicolor-icon-theme
# Plymouth's license text, for the keyboard layout sheet below.
BuildRequires:  plymouth
# keymap-render.png: the keyboard layout names at the password prompt, drawn by Plymouth's
# build from a font, at offsets compiled into Plymouth itself, so it can't be redrawn
# here. It is copied from this build of the spinner theme (user, 2026-12-19); OBS rebuilds
# this package when that one changes.
BuildRequires:  plymouth-theme-spinner
BuildRequires:  rsvg-convert
# %%update_bootloader_check_type_refresh_post and %%update_bootloader_posttrans.
BuildRequires:  update-bootloader-rpm-macros
BuildArch:      noarch

%description
The Varanus OS artwork, rendered from the layers in the project's
branding/art/ folder: the boot splash, the boot menu theme, the wallpapers
and the logos. This source package builds only the subpackages.

%package -n plymouth-branding-varanus
Summary:        Varanus OS boot splash
# keymap-render.png is Plymouth's (GPL-2.0-or-later).
License:        MIT AND CC-BY-SA-4.0 AND GPL-2.0-or-later
# The theme's font (Font=Noto Sans) and plugin, and plymouth-set-default-theme, as
# Tumbleweed's theme packages require it. Plymouth itself comes from varanus-base.
Requires:       google-noto-sans-fonts
Requires:       plymouth-plugin-two-step
Requires:       plymouth-scripts
# As Tumbleweed's own plymouth-branding packages: provide the capability and conflict with
# it, so only one provider is installed (docs/research/branding.md, task 1.2). The conflict
# alone makes zypper ask which to keep, and stop an unattended update; obsoleting
# Tumbleweed's providers replaces them without asking (task 3.5). Unversioned on purpose:
# not a rename, so every version of theirs, now and later.
Conflicts:      plymouth-branding
Provides:       plymouth-branding = %{version}
Obsoletes:      plymouth-branding-openSUSE
Obsoletes:      plymouth-branding-upstream
%{regenerate_initrd_requires}

%description -n plymouth-branding-varanus
The Varanus OS boot splash for Plymouth: the Varanus logo centered on navy,
with a spinner below it, and the disk password prompt, shutdown and update
screens. It is the default theme unless the administrator picks another one
with plymouth-set-default-theme. Installing it rebuilds the initrd.

%package -n grub2-branding-varanus
Summary:        Varanus OS boot menu theme
License:        MIT AND CC-BY-SA-4.0
# As grub2-branding-openSUSE: GRUB itself and /etc/default/grub.
Requires:       (grub2 or grub2-common)
# activate-theme (sh, awk, sed, grep, coreutils) in %%post and %%preun.
Requires(post): coreutils
Requires(post): gawk
Requires(post): grep
Requires(post): sed
Requires(preun): coreutils
Requires(preun): gawk
Requires(preun): grep
Requires(preun): sed
# As grub2-branding-openSUSE: provide the capability and conflict with it, so only one
# provider is installed, and obsolete every version of it (unversioned on purpose, as above),
# so zypper replaces it without asking (task 3.5).
# grub2-branding-upstream is not part of that scheme and may stay (task 1.2).
Conflicts:      grub2-branding
Provides:       grub2-branding = %{version}
Obsoletes:      grub2-branding-openSUSE

%description -n grub2-branding-varanus
The Varanus OS theme for the GRUB boot menu: the Varanus background and
wordmark, and a menu list with a scrollbar. Installing it sets GRUB_THEME
in %{_sysconfdir}/default/grub unless the administrator chose another
theme there.

%package -n varanus-wallpapers
Summary:        Varanus OS wallpapers
License:        CC-BY-SA-4.0

%description -n varanus-wallpapers
The Varanus OS wallpaper (the logo on the Varanus background) at sizes for
16:9, 16:10, 21:9 and 4:3 screens up to 4K, and the plain background without
the logo, for login and lock screens, and a preview of the login screen.

%package -n varanus-logos
Summary:        Varanus OS logos as icons
License:        CC-BY-SA-4.0
# The icon directories.
Requires:       hicolor-icon-theme

%description -n varanus-logos
The Varanus OS logos as hicolor icons: distributor-logo-varanus (the mark at
small sizes, the lizard head on navy from 64 px up) and varanus-logo (the
mark at every size). Also the full logo with the wordmark, 1600 px wide,
for splash and login screens.

%prep
cp %{SOURCE0} %{SOURCE1} .
cp %{_datadir}/licenses/plymouth/COPYING COPYING.plymouth
cp -r %{_sourcedir}/art .

%build
bash art/render out

%install
mkdir -p %{buildroot}%{_datadir}/plymouth/themes %{buildroot}%{_datadir}/grub2/themes \
         %{buildroot}%{_datadir}/wallpapers %{buildroot}%{_datadir}/varanus \
         %{buildroot}%{_datadir}/icons
cp -r out/plymouth/varanus %{buildroot}%{plytheme}
install -pm 0644 %{SOURCE3} %{buildroot}%{plytheme}/varanus.plymouth
install -pm 0644 %{_datadir}/plymouth/themes/spinner/keymap-render.png %{buildroot}%{plytheme}/
install -pm 0644 %{SOURCE2} %{buildroot}%{_datadir}/plymouth/plymouthd.defaults
cp -r out/grub2/varanus %{buildroot}%{grubtheme}
install -pm 0644 %{SOURCE4} %{buildroot}%{grubtheme}/theme.txt
install -Dpm 0755 %{SOURCE5} %{buildroot}%{_libexecdir}/grub2-branding-varanus/activate-theme
cp -r out/wallpapers/Varanus %{buildroot}%{_datadir}/wallpapers/
install -pm 0644 %{SOURCE6} %{buildroot}%{_datadir}/wallpapers/Varanus/metadata.json
cp -r out/backgrounds %{buildroot}%{_datadir}/varanus/
# The login screen preview tile, linked from varanus-desktop-kde's SDDM theme (design.md D6).
install -Dpm 0644 out/sddm/preview.png %{buildroot}%{_datadir}/varanus/sddm/preview.png
# The full logo for splash and login screens of any desktop (Plasma's: design.md D7).
install -Dpm 0644 out/logo/logo-1600.png %{buildroot}%{_datadir}/varanus/logos/varanus-logo-full.png
cp -r out/icons/hicolor %{buildroot}%{_datadir}/icons/
find %{buildroot}%{_datadir} -type d -exec chmod 0755 {} +
find %{buildroot}%{_datadir} -type f -exec chmod 0644 {} +
%fdupes %{buildroot}%{_datadir}

%check
# Every image at its size (design.md D1, D3, D4, D5), as an 8-bit RGB or RGBA PNG: GRUB
# reads only truecolor PNGs (task 1.5), and no other image here needs a palette.
fail() { echo "check: $*"; exit 1; }
size() {   # size FILE W H
  [ -f "$1" ] || fail "$1 missing"
  file -b "$1" | grep -q "^PNG image data, $2 x $3, 8-bit/color RGB" \
    || fail "$1: $(file -b "$1"), want $2 x $3 truecolor"
}
w=%{buildroot}%{_datadir}/wallpapers/Varanus/contents/images
for s in 1920x1080 2560x1440 3840x2160 1920x1200 2560x1600 3840x2400 2560x1080 3440x1440 \
         1600x1200; do
  size "$w/$s.png" "${s%%x*}" "${s#*x}"
done
[ "$(ls "$w" | wc -l)" = 9 ] || fail "$w: $(ls "$w" | wc -l) files, want 9"
size %{buildroot}%{_datadir}/varanus/backgrounds/background-3840x2160.png 3840 2160
size %{buildroot}%{_datadir}/varanus/sddm/preview.png 960 540
size %{buildroot}%{_datadir}/varanus/logos/varanus-logo-full.png 1600 867
# The wallpaper's metadata names its folder, so Image=Varanus finds it (design.md D5).
grep -q '"Id": "Varanus"' %{buildroot}%{_datadir}/wallpapers/Varanus/metadata.json
# Plymouth: the watermark sized for 1080p, 30 throbber and 36 animation frames, the prompt.
size %{buildroot}%{plytheme}/watermark.png 800 434
for i in $(seq -w 1 30); do size %{buildroot}%{plytheme}/throbber-00$i.png 32 32; done
for i in $(seq -w 1 36); do size %{buildroot}%{plytheme}/animation-00$i.png 32 32; done
size %{buildroot}%{plytheme}/bullet.png 10 10
size %{buildroot}%{plytheme}/capslock.png 24 28
size %{buildroot}%{plytheme}/entry.png 305 34
size %{buildroot}%{plytheme}/keyboard.png 36 36
size %{buildroot}%{plytheme}/lock.png 35 34
# Its width follows Plymouth's list of layouts.
file -b %{buildroot}%{plytheme}/keymap-render.png | grep -q '^PNG image data' \
  || fail "keymap-render.png is not a PNG"
[ "$(ls %{buildroot}%{plytheme} | wc -l)" = 74 ] || fail "plymouth: want 73 images and the theme"
# The defaults name this theme, and the theme its own folder and the two-step plugin.
grep -qx 'Theme=varanus' %{buildroot}%{_datadir}/plymouth/plymouthd.defaults
grep -qx 'ModuleName=two-step' %{buildroot}%{plytheme}/varanus.plymouth
grep -qx 'ImageDir=%{plytheme}' %{buildroot}%{plytheme}/varanus.plymouth
# GRUB: background, wordmark, nine-slice menu, selection and scrollbar pixmaps.
g=%{buildroot}%{grubtheme}
size "$g/background.png" 1920 1080
size "$g/wordmark.png" 560 97
for p in nw ne sw se; do size "$g/menu_$p.png" 12 12; done
size "$g/menu_n.png" 1 12
size "$g/menu_s.png" 1 12
size "$g/menu_w.png" 12 1
size "$g/menu_e.png" 12 1
size "$g/menu_c.png" 1 1
size "$g/select_w.png" 8 32
size "$g/select_c.png" 1 32
size "$g/select_e.png" 8 32
for p in frame thumb; do
  size "$g/scrollbar_${p}_n.png" 8 4
  size "$g/scrollbar_${p}_c.png" 8 1
  size "$g/scrollbar_${p}_s.png" 8 4
done
[ "$(ls "$g" | wc -l)" = 21 ] || fail "grub: want 20 images and theme.txt"
# Every file theme.txt names is there (the timeout_*.png pattern names none on purpose), and
# its only font is GRUB's built-in one.
for f in $(sed -n 's/.*\(file\|desktop-image\|_style\|scrollbar_frame\|scrollbar_thumb\|terminal-box\)[ :=]*"\([^"]*\)".*/\2/p' "$g/theme.txt" \
           | grep -v '^timeout_'); do
  ls $g/$f >/dev/null 2>&1 || fail "theme.txt names $f, not in the theme"
done
[ "$(grep -o '"[^"]*Regular [0-9]*"' "$g/theme.txt" | sort -u)" = '"Gnu Unifont Mono Regular 16"' ] \
  || fail "theme.txt names a font other than Unifont 16"
sh -n %{buildroot}%{_libexecdir}/grub2-branding-varanus/activate-theme
# Icons: both names at every hicolor size, and scalable.
i=%{buildroot}%{_datadir}/icons/hicolor
for s in 16 22 24 32 48 64 128 256 512; do
  for n in distributor-logo-varanus varanus-logo; do size "$i/${s}x$s/apps/$n.png" "$s" "$s"; done
done
for n in distributor-logo-varanus varanus-logo; do
  grep -q '<svg' "$i/scalable/apps/$n.svg" || fail "$n.svg is not an SVG"
done

%post -n plymouth-branding-varanus
%{regenerate_initrd_post}

%posttrans -n plymouth-branding-varanus
%{regenerate_initrd_posttrans}

%files -n plymouth-branding-varanus
%license LICENSE CC-BY-SA-4.0.txt COPYING.plymouth
# Co-owned, as plymouth-branding-openSUSE does: plymouth requires a plymouth-branding.
%dir %{_datadir}/plymouth
%{_datadir}/plymouth/plymouthd.defaults
%dir %{_datadir}/plymouth/themes
%{plytheme}/

%post -n grub2-branding-varanus
%{_libexecdir}/grub2-branding-varanus/activate-theme install
%update_bootloader_check_type_refresh_post grub2 grub2-efi

%preun -n grub2-branding-varanus
# On removal only, and before the files go: %%postun runs after activate-theme is erased.
if [ "$1" = 0 ]; then
  %{_libexecdir}/grub2-branding-varanus/activate-theme remove
fi

%postun -n grub2-branding-varanus
# On removal only. A removed package's %%posttrans doesn't run, so grub.cfg is rewritten here.
if [ "$1" = 0 ]; then
  %update_bootloader_check_type_refresh_post grub2 grub2-efi
  %{update_bootloader_posttrans}
fi

%posttrans -n grub2-branding-varanus
%{update_bootloader_posttrans}

%files -n grub2-branding-varanus
%license LICENSE CC-BY-SA-4.0.txt
# Co-owned, as grub2-branding-openSUSE does.
%dir %{_datadir}/grub2
%dir %{_datadir}/grub2/themes
%{grubtheme}/
%{_libexecdir}/grub2-branding-varanus/

%files -n varanus-wallpapers
%license CC-BY-SA-4.0.txt
%dir %{_datadir}/wallpapers
%{_datadir}/wallpapers/Varanus/
%dir %{_datadir}/varanus
%{_datadir}/varanus/backgrounds/
%{_datadir}/varanus/sddm/

%files -n varanus-logos
%license CC-BY-SA-4.0.txt
%{_datadir}/icons/hicolor/*/apps/distributor-logo-varanus.*
%{_datadir}/icons/hicolor/*/apps/varanus-logo.*
# Co-owned with varanus-wallpapers.
%dir %{_datadir}/varanus
%{_datadir}/varanus/logos/

%changelog
