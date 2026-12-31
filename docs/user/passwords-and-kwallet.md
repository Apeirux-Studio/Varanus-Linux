# Saved passwords and KDE Wallet on Varanus OS

Varanus OS turns off KDE Wallet (KWallet) until you turn it on. You get no wallet prompts, but
apps also have no safe place to keep passwords and login tokens. This page explains what that
means and how to turn the wallet on.

## What happens with the wallet off

Many apps keep their secrets in the "Secret Service", which KDE Wallet provides. With the
wallet off, nothing provides it, and apps do one of these:

- **GitHub CLI (`gh`)**: saves its login token in plain text in `~/.config/gh/hosts.yml`.
  Only your user can read the file.
- **Brave and other Chromium browsers**: keep saved passwords and cookies encrypted with a
  fixed key that is the same on every computer, which is barely better than plain text.
- **VSCodium and other Electron apps**: warn that no keyring was found, and keep extension
  logins with the same weak encryption.
- **Other apps that use the Secret Service** (libsecret): can't save the password, and ask
  for it each time.
<!-- Unverified on Varanus: the Brave, VSCodium and libsecret behavior (upstream Chromium and
Electron fallbacks). gh's plain-text token was seen on the user's machine, 2026-12-28. -->

If you use any of these and care about the secrets they keep, turn the wallet on.

## Turning the wallet on

Open a terminal (Konsole) and type:

```
kwriteconfig6 --file kwalletrc --group Wallet --key Enabled true
```

Then log out and log in again. The setting is yours alone: other users on the computer keep
the wallet off.

You can also do it in **System Settings > KDE Wallet**: tick **Enable the KDE wallet subsystem**
and click **Apply**.
<!-- Unverified: that the System Settings switch writes [Wallet] Enabled to ~/.config/kwalletrc
(docs/research/kwallet.md). -->

The first time an app saves a password, KDE Wallet asks you to create a wallet. Keep the
standard choice (Blowfish) and give it **the same password you log in with**. The wallet then
unlocks by itself when you log in. It can't do that if you log in automatically or with a
fingerprint: then it asks for its password the first time an app needs it.
<!-- Unverified on Varanus: the first-use dialog and the unlock at login by pam_kwallet6. -->

## After turning it on

Restart the apps that were open, so they find the wallet. Secrets saved before stay where they
were. For the GitHub CLI, log in again to move the token into the wallet:

```
gh auth login
```

`gh auth status` then says `(keyring)` after your account name.

## Turning it off again

```
kwriteconfig6 --file kwalletrc --group Wallet --key Enabled false
```

Then log out and log in again. The wallet file stays in `~/.local/share/kwalletd/`, so turning
the wallet back on later brings back what it kept.
