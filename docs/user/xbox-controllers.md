# Xbox controller drivers on Varanus OS

Varanus OS doesn't install the extra Xbox controller drivers for you. If you want them, you
install them with one command. This page explains which driver you need, how to install it,
and what happens when the gaming kernel updates.

## Which driver

- **xpadneo**: Xbox Wireless Controllers connected over Bluetooth.
- **xone**: Xbox One and Xbox Series X|S controllers and accessories connected with a cable or
  through Microsoft's Xbox Wireless Adapter (the USB dongle).

You can install either one or both. They work only with Varanus's gaming kernel
(`kernel-cachyos`), the kernel Varanus starts by default.

## Installing

Open a terminal (Konsole) and type:

```
sudo zypper install xpadneo-kmp-cachyos xone-kmp-cachyos
```

Leave out the one you don't need. Type your password when asked. Each driver also installs
its helper package (`xpadneo` or `xone`).

xone also installs `xone-dongle-firmware`, which downloads the Wireless Adapter's firmware
from Microsoft during the install. The firmware is Microsoft's own and comes in no package.
The install shows Microsoft's terms of use; by using the firmware you agree to them.

Restart your computer when the install is done.

If Secure Boot is on, the drivers need Varanus's signing key, the same one the gaming kernel
uses. If your computer starts the gaming kernel, the key is already enrolled. If not, see
[Secure Boot on Varanus OS](secure-boot.md).

## When the gaming kernel updates

Updates keep the drivers up to date. Sometimes a new gaming kernel comes out before the
driver is ready for it. The update installs the new kernel anyway, and Varanus keeps the
previous kernel installed together with its driver.

Until the driver for the new kernel arrives with a later update, you can use your controller
by starting the previous kernel: in the boot menu, choose the **Varanus OS** entry with the
older version number.
<!-- Unverified: the module loading after a boot into the previous kernel (docs/research/kmp.md
"Kernel update with no matching KMP" tested files and modprobe's dry run in a container). -->

## Removing

```
sudo zypper remove xpadneo-kmp-cachyos xone-kmp-cachyos
```

This removes each driver with its helper package.
