# Media codecs and the NVIDIA driver on Varanus OS

Varanus OS can't ship two things itself: the codecs for patented video and audio formats
(H.264, H.265, AAC and others), and NVIDIA's own graphics driver. **Varanus Setup** adds them
for you from the vendors that publish them, if you want them. This page explains what it
changes, how to do the same by hand, and how to undo it.

## What Varanus Setup offers

Varanus Setup opens after your first login. It only shows the offers that apply to your
computer. Each one asks for your password before it changes anything.

### Media codecs

This offer:

- adds the **Packman Essentials** repository, from the Packman mirror you choose, and
  trusts Packman's signing key only after checking that it matches the copy Varanus ships,
- switches the installed FFmpeg libraries, VLC and libheif packages to Packman's builds, which
  include the patented formats,
- installs GStreamer's codec plugins from Packman (`gstreamer-plugins-bad-codecs` and
  `gstreamer-plugins-ugly-codecs`),
- installs OpenH264, Cisco's H.264 codec, from openSUSE's OpenH264 repository (for Firefox
  and GStreamer),
- installs GStreamer's FFmpeg plugin (`gstreamer-plugins-libav`), so GStreamer apps decode
  through Packman's FFmpeg.

Packages that aren't codecs stay Tumbleweed's, even when Packman also has them. Updates keep
the switched packages on Packman's builds.

### NVIDIA's driver

This offer only appears on computers with an NVIDIA graphics card that NVIDIA's open kernel
module supports: the Turing generation or newer (GeForce GTX 16 and RTX 20 series, and every
later card). Older NVIDIA cards keep the open driver built into the system, and Varanus Setup
says so instead.

The offer shows NVIDIA's license. Tick **I accept NVIDIA's license** to enable the
**Install NVIDIA's driver** button. It then:

- adds NVIDIA's repository through Tumbleweed's `openSUSE-repos-Tumbleweed-NVIDIA` package,
  and trusts NVIDIA's signing key only after checking that it matches the copy Varanus ships,
- installs `varanus-nvidia`: NVIDIA's driver with its open kernel module (also built for
  Varanus's gaming kernel), the CUDA and OpenCL libraries, and `switcheroo-control` for
  laptops with two graphics chips.

Restart the computer afterwards to use the driver.

With Secure Boot on, Varanus Setup installs NVIDIA's driver only once Varanus's signing key is
enrolled. NVIDIA's driver turns off the built-in open driver, and until the key is enrolled the
computer starts a kernel that has no NVIDIA driver, so it would run without graphics
acceleration. Until then the NVIDIA offer tells you to run `sudo varanus-secureboot`, restart,
and confirm the enrollment on the blue screen at startup; at the next login it offers the
driver. See [Secure Boot on Varanus OS](secure-boot.md).

## Opening Varanus Setup again

Open **Varanus Setup** from the app menu (under System), or run `varanus-firstboot` in a
terminal.

At login it opens by itself when your account is an administrator, something is still left
to set up, and **Show at login** is ticked. Untick it to stop that. The app menu entry still
works.

The log at the bottom of the window shows each command it runs, on lines that start with `$`.
You can also run the same steps from a terminal, without the window:

<!-- test: helper -->
```
sudo /usr/libexec/varanus-firstboot/root codecs
```

For NVIDIA's driver, add `nvidia --accept-license` instead of `codecs`. That option means you
accept NVIDIA's license, which you can read in the window or in the steps below.

## Setting up the codecs by hand

These are the commands Varanus Setup runs. Answer `y` when zypper asks whether to continue.

1. Trust Packman's signing key, from the copy Varanus ships:

   <!-- test: codecs-key -->
   ```
   sudo rpm --import /usr/share/varanus-firstboot/vendor-repos/packman/keys/F8875B880D518B6B8C530D1345A1D0671ABD1AFB.asc
   ```

2. Add Packman Essentials and read it. This uses the mirror at ftp.fau.de; the next section
   lists the others.

   <!-- test: codecs-repo -->
   ```
   sudo zypper addrepo --refresh --priority 90 --name "Packman Essentials" https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/ packman
   sudo zypper refresh packman
   ```

3. Switch the installed codec packages to Packman's builds and add GStreamer's codec
   plugins, all in one command. zypper says "is already installed" for a package Packman
   doesn't have; that is fine.

   <!-- test: codecs-switch -->
   ```
   sudo zypper install --from packman $(rpm -qa --qf '%{NAME}\n' 'libavcodec[0-9]*' 'libavdevice*' 'libavfilter*' 'libavformat*' 'libavutil*' 'libpostproc*' 'libswresample*' 'libswscale*' 'ffmpeg-[0-9]*' 'libfdk-aac*' 'libheif*' vlc 'vlc-*' 'libvlc*') gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs
   ```

4. Install OpenH264 and GStreamer's FFmpeg plugin:

   <!-- test: codecs-openh264 -->
   ```
   sudo zypper install mozilla-openh264 'libgstopenh264.so()(64bit)' gstreamer-plugins-libav
   ```

To see which packages come from Packman:

<!-- test: packman-list -->
```
rpm -qa --qf '%{NAME}\n' 'vendor=*packman*'
```

### Packman mirrors

| Name for `--mirror` | Server | Packman Essentials URL |
|---|---|---|
| `fau` (the default) | ftp.fau.de (Erlangen, Germany) | `https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/` |
| `aachen` | ftp.halifax.rwth-aachen.de (Aachen, Germany) | `https://ftp.halifax.rwth-aachen.de/packman/suse/openSUSE_Tumbleweed/Essentials/` |
| `goettingen` | ftp.gwdg.de (Göttingen, Germany) | `https://ftp.gwdg.de/pub/linux/misc/packman/suse/openSUSE_Tumbleweed/Essentials/` |
| `karneval` | mirror.karneval.cz (Czech Republic) | `https://mirror.karneval.cz/pub/linux/packman/suse/openSUSE_Tumbleweed/Essentials/` |
| `aliyun` | mirrors.aliyun.com (China) | `https://mirrors.aliyun.com/packman/suse/openSUSE_Tumbleweed/Essentials/` |

## Installing NVIDIA's driver by hand

Only do this for a Turing or newer NVIDIA card (see above). With Secure Boot on, enroll
Varanus's signing key first, for the reason given above: if `sudo varanus-secureboot status`
lists a certificate as missing or pending, run `sudo varanus-secureboot`, restart, and confirm
the enrollment (see [Secure Boot on Varanus OS](secure-boot.md)).

1. Trust NVIDIA's signing key, from the copy Varanus ships:

   <!-- test: nvidia-key -->
   ```
   sudo rpm --import /usr/share/varanus-firstboot/vendor-repos/nvidia/keys/2FB03195DECD49492BD1C17AB1D0D788DB27FD5A.asc
   ```

2. Add NVIDIA's repository and read it:

   <!-- test: nvidia-repo -->
   ```
   sudo zypper install openSUSE-repos-Tumbleweed-NVIDIA
   sudo zypper refresh
   ```

3. Install the driver:

   <!-- test: nvidia-install -->
   ```
   sudo zypper install varanus-nvidia
   ```

   zypper shows NVIDIA's license, one page at a time (press Space for the next page, or `q`
   to skip to the end), then asks "Do you agree with the terms of the license?". Type `yes`
   to install the driver.

4. Restart the computer.

## When `zypper dup` reports a problem with Packman

Packman builds its packages from Tumbleweed's. When Tumbleweed updates FFmpeg, VLC or a
library they use, Packman has to rebuild them, which can take a few days. Until then
`zypper dup` may stop with a "Problem:" about a codec package.

- Choose `c` (cancel), wait a day or two, and try again:

  <!-- test: dup-retry -->
  ```
  sudo zypper refresh
  sudo zypper dup
  ```

- Don't pick a solution that would "deinstall" packages or "break" one "by ignoring some of
  its dependencies".
- Don't run `zypper dup --allow-vendor-change` while Packman is set up: it also moves
  packages that aren't codecs to Packman's builds.
- If you don't want to wait, switch back from Packman (next section) and set the codecs up
  again later.

If zypper can't download from Packman (a download error that names the mirror), the mirror
may be down. Try again later, or move to another mirror from the table above, here `aachen`:

<!-- test: mirror -->
```
sudo zypper removerepo packman
sudo /usr/libexec/varanus-firstboot/root codecs --mirror aachen
```

Instead of the second command you can open Varanus Setup, which offers the codecs again,
and pick the mirror there.

A warning that Packman's signing key "has expired" doesn't stop the update. When Packman
extends its key, zypper picks up the new one by itself at the next refresh.

## Switching back from Packman

This puts back Tumbleweed's builds, which can't play the patented formats. OpenH264 and
GStreamer's FFmpeg plugin stay: they come from openSUSE, not Packman.

1. Remove Packman Essentials:

   <!-- test: back-repo -->
   ```
   sudo zypper removerepo packman
   ```

2. Put back Tumbleweed's builds of the packages that came from Packman. zypper says "is
   already installed" for the ones Tumbleweed doesn't have; the next step removes those.

   <!-- test: back-install -->
   ```
   sudo zypper install --oldpackage --from repo-oss $(rpm -qa --qf '%{NAME}\n' 'vendor=*packman*')
   ```

3. Remove what is left from Packman: GStreamer's codec plugins and the encoder libraries
   Packman's FFmpeg uses. Read the list zypper shows before you answer `y`.

   <!-- test: back-remove -->
   ```
   sudo zypper remove $(rpm -qa --qf '%{NAME}\n' 'vendor=*packman*')
   ```

4. Remove Packman's signing key:

   <!-- test: back-key -->
   ```
   sudo rpm -e gpg-pubkey-1abd1afb
   ```

Varanus Setup now offers the codecs again at login. Untick **Show at login** if you don't
want that.

## Removing NVIDIA's driver

1. Remove the driver and the packages that came with it:

   <!-- test: nvidia-remove -->
   ```
   sudo zypper remove --clean-deps varanus-nvidia
   ```

2. Remove NVIDIA's repository and signing key:

   <!-- test: nvidia-remove-repo -->
   ```
   sudo zypper remove openSUSE-repos-Tumbleweed-NVIDIA
   sudo rpm -e gpg-pubkey-db27fd5a
   ```

3. Restart the computer. It now uses the open driver built into the system.

Varanus Setup offers NVIDIA's driver again at login. Untick **Show at login** if you don't
want that.
