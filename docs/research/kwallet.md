# KWallet off by default (2026-12-14)

Repro: `docker run --rm -v "$PWD/tests/kwallet:/t:ro" opensuse/tumbleweed bash /t/disabled-test.sh`
(kwalletd6 6.32.0, pam_kwallet6 6.8.4, plasma6-nm 6.8.4). Decision: decisions.md "KWallet off by default".

| Configuration | kwalletd6 | ksecretd started directly | Secret Service |
|---|---|---|---|
| no vendor file | enabled | stays running | provided |
| `/etc/xdg/kwalletrc`, `[Wallet] Enabled=false` | exits (255) | exits (255) | not provided |
| same, user's `~/.config/kwalletrc` has `[Wallet] Enabled=true` | enabled | stays running | provided |
| `[Wallet]` and `[KSecretD]` off, user turns both on | enabled | stays running | provided |
| `[Wallet]` and `[KSecretD]` off, user turns only `[Wallet]` on | `isEnabled` false | exits | not provided |
| `/usr/etc/xdg/kwalletrc`, `XDG_CONFIG_DIRS` unset | enabled (file not read) | stays running | provided |
| `/usr/etc/xdg/kwalletrc`, `XDG_CONFIG_DIRS` from the login profile | exits | exits | not provided |

- `[Wallet] Enabled=false` alone turns off both daemons. Don't set `[KSecretD]` too: a user who
  then turns on only `[Wallet]` gets a wallet that stays off.
- `/etc/xdg` works with or without `XDG_CONFIG_DIRS`; `/usr/etc/xdg` only with it.
- No Tumbleweed package ships `/etc/xdg/kwalletrc`.
- Wi-Fi: plasma-nm 6.8.4 uses QtKeychain, not KWallet directly (symbols in its libraries), and its
  secret agent skips storage when `QKeychain::isAvailable()` is false (upstream source). Its editor
  asks the same. **Unverified**: that a new Wi-Fi password is then saved system-wide by
  NetworkManager and isn't asked for again. Check on hardware with Wi-Fi.
- **Unverified**: that the switch in System Settings writes `[Wallet] Enabled` to the user's file.
- User guide (what has no Secret Service, turning the wallet on): docs/user/passwords-and-kwallet.md.
