# Secure Boot on Varanus OS

Varanus OS works with Secure Boot on or off. With it on, your computer needs one extra
step, once: you approve Varanus's signing key on a blue screen at startup. This page
explains that step.

## Why the extra step

Secure Boot only starts software signed with a key the computer trusts. Varanus's gaming
kernel and its drivers (NVIDIA, Xbox controllers) are signed with Varanus's own key, which
your computer doesn't know yet. Approving the key once, on the startup screen, tells it to
trust that key from now on. This is called "enrolling" the key, and the screen is the "MOK
manager" (MOK: Machine Owner Key).

Until the key is enrolled, Varanus starts with its standard kernel instead of the gaming
kernel, so the system still works.

If Secure Boot is off, you don't need any of this.

## After installing

When Secure Boot is on, the installer prepares the enrollment for you and shows a message
about it. On the first restart after the install:

1. A blue screen titled **Shim UEFI key management** says **Press any key to perform MOK
   management**. Press a key before the countdown ("Booting in 10 seconds") runs out.
2. Choose **Enroll MOK** (press the down arrow, then Enter).
3. Choose **Continue** (down arrow, then Enter).
4. When asked whether to enroll the key, choose **Yes** (down arrow, then Enter).
5. Type the password of the user account you created in the installer, then press Enter.
6. Choose **Reboot**.

Varanus now starts with the gaming kernel.

The blue screen uses a US keyboard layout. If your password has symbols or letters that sit
elsewhere on your keyboard, type them where they would be on a US keyboard. If it doesn't
work, use the next section to set a new password made only of letters and digits.

## If you missed the screen, or a notification asks you

Missed the countdown? No problem: Varanus starts normally with its standard kernel. You
can queue the enrollment again at any time. Varanus also shows a "Secure Boot key not
enrolled" notification after you log in whenever a key still needs enrolling. That happens
when you:

- missed the blue screen after the install,
- turned Secure Boot on after installing,
- installed without the Varanus installer (for example, moved from Tumbleweed),
- or got a new Varanus key in an update (the current key is valid until February 2029).

To enroll:

1. Open a terminal (Konsole on KDE Plasma) and run:

   ```
   sudo varanus-secureboot
   ```

2. Enter your password when asked.
3. Choose a one-time password when asked, and type it twice. Letters and digits are the
   safest choice (see the keyboard note above). You only need it once, on the blue screen.
4. Restart the computer and follow the steps in "After installing", typing this one-time
   password in step 5.

## Checking the state

```
sudo varanus-secureboot status
```

This shows whether Secure Boot is on, and for each signing key whether it is
**enrolled**, **pending** (it will be enrolled at the next restart), or **missing** (run
`sudo varanus-secureboot`). Keys that come with Tumbleweed itself are trusted already and
show as enrolled.
