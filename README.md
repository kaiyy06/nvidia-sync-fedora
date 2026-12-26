<p align="center">
  <img src="assets/logo.svg" alt="nvidia-sync-fedora logo: two sync arrows around a terminal prompt" width="128" height="128">
</p>

# nvidia-sync-fedora

[![ShellCheck](https://github.com/kaiyy06/nvidia-sync-fedora/actions/workflows/shellcheck.yml/badge.svg)](https://github.com/kaiyy06/nvidia-sync-fedora/actions/workflows/shellcheck.yml)
[![License: MIT](https://img.shields.io/github/license/kaiyy06/nvidia-sync-fedora)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/kaiyy06/nvidia-sync-fedora)](https://github.com/kaiyy06/nvidia-sync-fedora/releases)
![Fedora 44 tested](https://img.shields.io/badge/Fedora-44%20tested-blue)

Unofficial scripts that install NVIDIA Sync, the desktop app for connecting to
DGX Spark and other remote NVIDIA systems, on Fedora Linux (an RPM-based
distribution), per user and without root.

**Disclaimer.** This is an unofficial, community project. It is not affiliated
with, sponsored by, or endorsed by NVIDIA. This repository does not contain or
redistribute any NVIDIA software. `install.sh` downloads NVIDIA Sync from
NVIDIA's official Debian repository
(`workbench.download.nvidia.com`) and checks the package's SHA256 against
NVIDIA's package index before installing. NVIDIA Sync remains NVIDIA's
proprietary software under NVIDIA's own license terms.

NVIDIA and NVIDIA Sync are trademarks of NVIDIA Corporation. The names are
used here only to identify the software these scripts install.

## Quick start

Clone the repository and run the installer:

```bash
git clone https://github.com/kaiyy06/nvidia-sync-fedora.git
cd nvidia-sync-fedora
./install.sh
```

Or, without git, download the release tarball and run the same installer:

```bash
curl -LO https://github.com/kaiyy06/nvidia-sync-fedora/archive/refs/tags/v1.0.0.tar.gz
tar -xzf v1.0.0.tar.gz
cd nvidia-sync-fedora-1.0.0
./install.sh
```

Then open NVIDIA Sync from the application menu, or run `nvidia-sync` in a
terminal. Install the requirements listed below first if the script reports
missing packages.

## How it works

1. Fetches NVIDIA's Debian package index from `workbench.download.nvidia.com`.
2. Picks the newest `nvidia-sync` version, or the one given with `--version`.
3. Downloads the `.deb` package from NVIDIA's repository.
4. Verifies its SHA256 against the index entry.
5. Unpacks the app into `~/.local/share/nvidia-sync/app`.
6. Creates the `nvidia-sync` launcher link, menu entry, icon and `nvsync:` URL
   handler, all under your home directory. If none of `xdg-terminal-exec`,
   `gnome-terminal` or `ptyxis` is installed, it also writes a small terminal
   shim at `~/.local/bin/xdg-terminal-exec` (see [Notes](#notes)).

## What it does not do

- It does not run as root, use `sudo`, or install system packages. It only
  checks for the runtime packages and prints the command to install them.
- It does not modify NVIDIA's application files. The upstream launcher is used
  unchanged.
- It sends no telemetry of its own. The only network requests are for the
  package index and the `.deb` file.
- It does not redistribute NVIDIA Sync. No NVIDIA software is stored in this
  repository.

## Why this exists

NVIDIA publishes NVIDIA Sync only as an Ubuntu `.deb`. It is an Electron app
whose package scripts assume Debian/Ubuntu (`/opt`, AppArmor, `dpkg` hooks).
These scripts unpack the package into `~/.local/share/nvidia-sync` and wire up
the launcher, menu entry, icon and `nvsync:` URL handler the way a Fedora user
would expect.

## Requirements

- Fedora on x86_64. Tested on Fedora 44, KDE Plasma 6, Wayland (see
  [Compatibility](#compatibility)).
- `binutils` (provides `ar`): `sudo dnf install binutils`
- Runtime packages. `install.sh` checks for these and prints the exact command if
  any are missing:

  ```
  sudo dnf install gtk3 libnotify nss libXScrnSaver libXtst xdg-utils at-spi2-core libuuid libsecret
  ```

- Network access to `workbench.download.nvidia.com` (unless you use `--deb`)

## Install options

| Option | Meaning |
| --- | --- |
| `--deb PATH` | Install from a local `nvidia-sync*.deb` instead of downloading. Its SHA256 must match an entry in NVIDIA's index. |
| `--version VER` | Download a specific version from the index (e.g. `0.162.0-9`). Default is the newest. |
| `--skip-verify` | With `--deb` only: skip the index check, e.g. when offline. Use only for a file you trust. |
| `-h`, `--help` | Show usage. |

Installed locations (all under your home directory):

- `~/.local/share/nvidia-sync/app/`: the application
- `~/.local/share/nvidia-sync/VERSION`: installed version
- `~/.local/bin/nvidia-sync`: launcher symlink (add `~/.local/bin` to `PATH` if it is not there)
- `~/.local/bin/xdg-terminal-exec`: terminal shim, only when none of `xdg-terminal-exec`, `gnome-terminal` or `ptyxis` is installed (see [Notes](#notes))
- `~/.local/share/applications/nvidia-sync.desktop`: menu entry
- `~/.local/share/icons/hicolor/512x512/apps/nvidia-sync.png`: icon

## Update

Re-run `./install.sh`. It downloads the newest version (or use `--version`) and
replaces the app directory. Quit NVIDIA Sync first; the script refuses to
replace files while the app is running.

## Uninstall

```bash
./uninstall.sh          # removes the app, links, terminal shim (if install.sh wrote it), menu entry and icon; keeps settings
./uninstall.sh --purge  # also deletes ~/.config/NVIDIA/Sync
```

`uninstall.sh` removes only the paths `install.sh` creates. It leaves other
files in `~/.local/share/applications` and `~/.local/share/icons` alone.

## Compatibility

| Platform | Status |
| --- | --- |
| Fedora 44, KDE Plasma 6 (Wayland), x86_64 | Tested |
| Other Fedora versions | Untested, reports welcome |
| Other Fedora editions and spins, such as Workstation (GNOME) or Silverblue/Kinoite (atomic) | Untested, reports welcome |
| Other RPM-based distributions | Untested, reports welcome |
| aarch64 (ARM) | Not supported: NVIDIA publishes amd64 packages only |

Tested with NVIDIA Sync 0.162.0-9.

If you try another version or spin, please open an issue with the output of
`cat /etc/fedora-release`, your desktop environment, and whether NVIDIA Sync
started.

## Troubleshooting

- **`'ar' not found`**: install binutils with `sudo dnf install binutils`.
- **Missing runtime packages**: the script prints the exact `sudo dnf install`
  command. Run it, then re-run `./install.sh`.
- **"NVIDIA Sync is running"**: quit it from the tray icon (Quit), then re-run
  the script.
- **Tray icon not visible on KDE**: open System Tray settings in Plasma and
  make sure the NVIDIA Sync entry is enabled. The icon uses the
  StatusNotifierItem protocol.
- **`nvidia-sync` not found in a terminal**: `~/.local/bin` is not in your
  `PATH`.
  - fish: `fish_add_path ~/.local/bin`
  - bash: add `export PATH="$HOME/.local/bin:$PATH"` to `~/.bashrc`, then open a
    new shell.
- **App does not start**: run `nvidia-sync` from a terminal and include its
  full output in a bug report.
- **`xdg-mime` prints "qtpaths: command not found" on KDE**: this message is
  harmless. The URL handler is still registered.
- **Terminal button missing, or `No terminal emulator found (tried xdg-terminal-exec, gnome-terminal, ptyxis)`**:
  NVIDIA Sync checks for a terminal only when it starts. Check that
  `~/.local/bin/xdg-terminal-exec` exists, and re-run `./install.sh` if it does
  not. Then fully quit NVIDIA Sync, including the tray icon, and reopen it. If
  no terminal is installed, the shim has nothing to run: install one, such as
  `sudo dnf install konsole`.

## Notes

- **XWayland.** The upstream launcher forces `--ozone-platform=x11`, so the app
  runs under XWayland on a Wayland session. The launcher is left unchanged.
- **In-app updater.** The app's built-in updater is configured for the `.deb`
  package type and will not work here. To update, re-run `install.sh`.
- **Sandbox.** Chromium's sandbox needs unprivileged user namespaces, which
  Fedora enables by default. `install.sh` checks this and warns if they are
  missing. It does not set up the setuid sandbox, because that needs root.
- **Upstream package scripts are not run.** The package's `postinst`,
  `postrm` and AppArmor profile are Debian-specific and are not executed.
- **Terminal button.** NVIDIA Sync's Terminal button looks only for
  `xdg-terminal-exec`, `gnome-terminal` or `ptyxis` on `PATH`. If none is
  installed (common on KDE), `install.sh` writes a small
  `~/.local/bin/xdg-terminal-exec` shim that runs the command in the first of
  konsole, kgx, xfce4-terminal, kitty, alacritty, foot, wezterm or xterm it
  finds. It is skipped if gnome-terminal, ptyxis or a real `xdg-terminal-exec`
  is already on `PATH`, and it defers to a real `xdg-terminal-exec` installed
  later. An existing file at that path that the script did not write is left
  alone. `uninstall.sh` removes the shim only if it wrote it. NVIDIA Sync checks
  for these launchers only at startup, so after the shim is added, fully quit
  Sync (including the tray icon) and reopen it.

## Contributing

Bug reports, compatibility reports for other Fedora versions and spins, and
pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the
workflow and the issue templates for reports.

## License

The scripts and documentation in this repository are MIT-licensed (see
[LICENSE](LICENSE)). NVIDIA Sync itself is not covered by this license.
