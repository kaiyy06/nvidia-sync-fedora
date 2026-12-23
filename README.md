# nvidia-sync-fedora

Unofficial scripts that install
[NVIDIA Sync](https://docs.nvidia.com/sync/latest/index.html) on
Fedora (KDE Plasma, x86_64) for your user account, without root.

**Disclaimer.** This is an unofficial, community project. It is not affiliated
with, sponsored by, or endorsed by NVIDIA. This repository does not contain or
redistribute any NVIDIA software. `install.sh` downloads NVIDIA Sync from
NVIDIA's official Debian repository
(`workbench.download.nvidia.com`) and checks the package's SHA256 against
NVIDIA's package index before installing. NVIDIA Sync remains NVIDIA's
proprietary software under NVIDIA's own license terms.

NVIDIA and NVIDIA Sync are trademarks of NVIDIA Corporation. The names are
used here only to identify the software these scripts install.

## Why this exists

NVIDIA publishes NVIDIA Sync only as an Ubuntu `.deb`. It is an Electron app
whose package scripts assume Debian/Ubuntu (`/opt`, AppArmor, `dpkg` hooks).
These scripts unpack the package into `~/.local/share/nvidia-sync` and wire up
the launcher, menu entry, icon and `nvsync:` URL handler the way a Fedora user
would expect.

## Requirements

- Fedora on x86_64 (tested on Fedora 44, KDE Plasma 6, Wayland)
- `binutils` (provides `ar`): `sudo dnf install binutils`
- Runtime packages. `install.sh` checks for these and prints the exact command if
  any are missing:

  ```
  sudo dnf install gtk3 libnotify nss libXScrnSaver libXtst xdg-utils at-spi2-core libuuid libsecret
  ```

- Network access to `workbench.download.nvidia.com` (unless you use `--deb`)

## Install

```bash
git clone https://github.com/kaiyy06/nvidia-sync-fedora.git
cd nvidia-sync-fedora
./install.sh
```

Options:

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
- `~/.local/share/applications/nvidia-sync.desktop`: menu entry
- `~/.local/share/icons/hicolor/512x512/apps/nvidia-sync.png`: icon

## Update

Re-run `./install.sh`. It downloads the newest version (or use `--version`) and
replaces the app directory. Quit NVIDIA Sync first; the script refuses to
replace files while the app is running.

## Uninstall

```bash
./uninstall.sh          # removes the app, links, menu entry and icon; keeps settings
./uninstall.sh --purge  # also deletes ~/.config/NVIDIA/Sync
```

`uninstall.sh` removes only the paths `install.sh` creates. It leaves other
files in `~/.local/share/applications` and `~/.local/share/icons` alone.

## Notes

- **XWayland.** The upstream launcher forces `--ozone-platform=x11`, so the app
  runs under XWayland on a Wayland session. The launcher is left unchanged.
- **In-app updater.** The app's built-in updater is configured for the `.deb`
  package type and will not work here. To update, re-run `install.sh`.
- **Tray icon on KDE.** The tray icon uses the StatusNotifierItem protocol.
  If it does not appear, check that the Plasma system tray has the app's entry
  enabled.
- **Sandbox.** Chromium's sandbox needs unprivileged user namespaces, which
  Fedora enables by default. `install.sh` checks this and warns if they are
  missing. It does not set up the setuid sandbox, because that needs root.
- **Upstream package scripts are not run.** The package's `postinst`,
  `postrm` and AppArmor profile are Debian-specific and are not executed.

## Tested with

- Fedora 44 KDE Plasma 6 (Wayland), x86_64
- NVIDIA Sync 0.162.0-9

## License

The scripts and documentation in this repository are MIT-licensed (see
[LICENSE](LICENSE)). NVIDIA Sync itself is not covered by this license.
