# Updating Varanus OS

Varanus OS is a rolling release: it follows Tumbleweed, which ships new packages every few
days. One command updates the whole system:

```
sudo varanus-update
```

It asks for your password, then:

1. refreshes the package repositories,
2. runs `zypper dup`, Tumbleweed's distribution upgrade, with its usual summary and
   question (answer `y` to go on),
3. installs the optimized library copies your computer can use (below).

If you answer `n`, or the upgrade stops on a problem, nothing else runs. If only step 3
fails, for example because a download broke off, the system is still updated, and
`varanus-update` tells you how to retry.

To answer yes to everything, add `-y`: `sudo varanus-update -y`.

Plain `sudo zypper dup` still works. It just skips step 3.

## Optimized library copies

Tumbleweed builds some libraries twice: once for every x86-64 CPU, and once more for newer
CPUs (packages named like `libzstd1-x86-64-v3`). On a CPU that supports them, programs load
the faster copy by themselves. Stock Tumbleweed installs these copies through "recommended"
packages. Varanus turns recommended packages off, so it installs the copies itself.

To see which copies your system could use and doesn't have yet:

```
varanus-hwcaps
```

To install them:

```
sudo varanus-hwcaps install
```

Only copies of packages you have installed are listed, and only for the levels your CPU
supports. A new Varanus install already has them.

After you install software with `zypper`, a line like this may appear at the end:

```
2 optimized library copies are available for this CPU: sudo varanus-hwcaps install
```

It's a reminder only; nothing was installed. `sudo varanus-update` also installs them the
next time you update.

### Leaving copies out

A copy you lock with zypper is never listed or installed. To leave out one copy:

```
sudo zypper addlock libzstd1-x86-64-v3
```

To leave out all of them:

```
sudo zypper addlock '*-x86-64-v*'
```

To undo a lock, remove it with the same name:

```
sudo zypper removelock libzstd1-x86-64-v3
sudo zypper removelock '*-x86-64-v*'
```

A lock only stops new installs. Copies you already have stay until you remove them with
`sudo zypper remove`.
