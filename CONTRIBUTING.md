# Contributing

Thanks for helping improve these scripts. This project installs NVIDIA Sync on
Fedora for a single user. It is unofficial and not affiliated with NVIDIA.

## Reporting bugs

Open an issue using the bug report form. Include your Fedora version, your
NVIDIA Sync version (`cat ~/.local/share/nvidia-sync/VERSION`), and the full
output of `install.sh`. Read the troubleshooting section of the README first.

Problems with NVIDIA Sync itself, such as features, DGX Spark connections, or
accounts, belong with NVIDIA. See the links offered when you start a new issue.

Never paste tokens, hostnames, IP addresses, or keys.

## Testing changes

1. Make a copy of the package, or use the official download, and run the
   installer against that local file:

   ```bash
   ./install.sh --deb /path/to/nvidia-sync.deb
   ```

2. Launch `nvidia-sync` and confirm the app starts.
3. Click the Terminal button and confirm a terminal window opens. If you added
   the terminal shim while NVIDIA Sync was running, fully quit it (including
   the tray icon) and reopen it first.
4. Remove the installation:

   ```bash
   ./uninstall.sh
   ```

   Confirm that `~/.local/bin/xdg-terminal-exec` is gone if `install.sh`
   created it.

5. Reinstall with `./install.sh` and confirm the result matches steps 2 and 3.

Test on Fedora where possible, and say which version in the pull request.

## Style

- Bash scripts use `#!/usr/bin/env bash` and `set -euo pipefail`.
- Scripts must never run as root or call `sudo`.
- Lint before submitting:

  ```bash
  shellcheck -x -S style install.sh uninstall.sh
  ```

## Hard rule: no NVIDIA files

Do not commit NVIDIA binaries, packages (`.deb`, `.rpm`), icons, screenshots
showing NVIDIA branding, or any other NVIDIA files. The scripts download
NVIDIA Sync from NVIDIA's repository at install time. Pull requests that add
NVIDIA files may be closed without review.

## License

By contributing, you agree that your contributions are licensed under the MIT
License in [LICENSE](LICENSE).
