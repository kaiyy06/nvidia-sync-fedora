#!/usr/bin/env bash
#
# install.sh - install NVIDIA Sync for the current user on Fedora.
#
# NVIDIA ships NVIDIA Sync only as an Ubuntu .deb. This script downloads that
# package from NVIDIA's official apt repository (or uses a local copy), checks
# its SHA256 against NVIDIA's index, and unpacks the app under your home
# directory. It never runs as root and never installs system packages.
#
# Unofficial. Not affiliated with or endorsed by NVIDIA.
set -euo pipefail

INDEX_URL="https://workbench.download.nvidia.com/stable/linux/debian/dists/default/proprietary/binary-amd64/Packages"
REPO_BASE="https://workbench.download.nvidia.com/stable/linux/debian/"
RUNTIME_RPMS=(gtk3 libnotify nss libXScrnSaver libXtst xdg-utils at-spi2-core libuuid libsecret)

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
BASE_DIR="$DATA_HOME/nvidia-sync"
APP_DIR="$BASE_DIR/app"
LAUNCHER="$APP_DIR/nvidia-sync"
VERSION_FILE="$BASE_DIR/VERSION"
ICON_FILE="$DATA_HOME/icons/hicolor/512x512/apps/nvidia-sync.png"
DESKTOP_FILE="$DATA_HOME/applications/nvidia-sync.desktop"
BIN_DIR="$HOME/.local/bin"
BIN_LINK="$BIN_DIR/nvidia-sync"
TERM_SHIM="$BIN_DIR/xdg-terminal-exec"

DEB_PATH=""
WANT_VERSION=""
SKIP_VERIFY=0
WORK=""
STAGE=""

info() { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

cleanup() {
  if [[ -n "$STAGE" && -e "$STAGE" ]]; then
    rm -rf -- "$STAGE"
  fi
  if [[ -n "$WORK" && -d "$WORK" ]]; then
    rm -rf -- "$WORK"
  fi
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Usage: install.sh [--deb PATH] [--version VER] [--skip-verify]

Installs NVIDIA Sync into ~/.local/share/nvidia-sync for the current user.
Re-run it to update. No root or sudo is needed.

Options:
  --deb PATH       Install from a local nvidia-sync .deb instead of downloading.
                   Its SHA256 must match an nvidia-sync entry in NVIDIA's index.
  --version VER    Download this specific version (e.g. 0.162.0-9) from the index
                   instead of the newest one.
  --skip-verify    With --deb only: skip the index checksum check (needed when
                   the index cannot be reached). Use only for files you trust.
  -h, --help       Show this help and exit.

Runtime packages (Fedora): gtk3 libnotify nss libXScrnSaver libXtst xdg-utils
at-spi2-core libuuid libsecret. If any are missing, the script prints the
sudo dnf command to run.
EOF
}

re_escape() {
  printf '%s' "$1" | sed -e 's/[][\.*^$+?(){}|]/\\&/g'
}

# Writes $TERM_SHIM: a small xdg-terminal-exec stand-in for desktops (such as
# KDE) that have no xdg-terminal-exec, gnome-terminal or ptyxis. NVIDIA Sync's
# Terminal button only looks for those three names on PATH.
install_terminal_shim() {
  local marker='# nvidia-sync-fedora: terminal shim'
  local term real_shim tmp dir candidate
  local -a dirs

  if [[ -e "$TERM_SHIM" || -L "$TERM_SHIM" ]]; then
    if [[ ! -f "$TERM_SHIM" || -L "$TERM_SHIM" ]] || ! grep -qxF -- "$marker" "$TERM_SHIM"; then
      warn "$TERM_SHIM already exists and is not ours; leaving it alone (the Terminal button may not work)"
      return 0
    fi
  fi

  if command -v gnome-terminal >/dev/null 2>&1 || command -v ptyxis >/dev/null 2>&1; then
    info "gnome-terminal or ptyxis is on PATH; not installing the terminal shim"
    return 0
  fi

  real_shim="$(readlink -f -- "$TERM_SHIM" 2>/dev/null || true)"
  IFS=: read -ra dirs <<<"${PATH:-}"
  for dir in "${dirs[@]}"; do
    candidate="$dir/xdg-terminal-exec"
    if [[ -x "$candidate" && "$(readlink -f -- "$candidate")" != "$real_shim" ]]; then
      info "a real xdg-terminal-exec is on PATH at $candidate; not installing the terminal shim"
      return 0
    fi
  done

  tmp="$(mktemp "$BIN_DIR/.xdg-terminal-exec.XXXXXX")"
  cat > "$tmp" <<'EOF'
#!/usr/bin/env bash
# nvidia-sync-fedora: terminal shim
# Installed by nvidia-sync-fedora so NVIDIA Sync's Terminal button works on
# desktops without xdg-terminal-exec, gnome-terminal or ptyxis. It runs the
# given command in the first terminal emulator it finds. Removed by uninstall.sh.
# Usage: xdg-terminal-exec [command [args...]]
set -euo pipefail

self=$(readlink -f -- "$0")

# Defer to a real xdg-terminal-exec if one is installed later.
IFS=: read -ra dirs <<< "${PATH:-}"
for dir in "${dirs[@]}"; do
  candidate="$dir/xdg-terminal-exec"
  if [[ -x $candidate && $(readlink -f -- "$candidate") != "$self" ]]; then
    exec "$candidate" "$@"
  fi
done

have() { command -v "$1" >/dev/null 2>&1; }

term=""
for t in konsole gnome-terminal ptyxis kgx xfce4-terminal kitty alacritty foot wezterm xterm; do
  if have "$t"; then
    term=$t
    break
  fi
done

if [[ -z $term ]]; then
  echo "xdg-terminal-exec: no terminal emulator found (tried konsole, gnome-terminal, ptyxis, kgx, xfce4-terminal, kitty, alacritty, foot, wezterm, xterm)" >&2
  exit 1
fi

if (($# == 0)); then
  exec "$term"
fi

case $term in
  konsole) exec "$term" -e "$@" ;;
  gnome-terminal) exec "$term" -- "$@" ;;
  ptyxis) exec "$term" -- "$@" ;;
  kgx) exec "$term" -- "$@" ;;
  xfce4-terminal) exec "$term" -x "$@" ;;
  kitty) exec "$term" "$@" ;;
  alacritty) exec "$term" -e "$@" ;;
  foot) exec "$term" "$@" ;;
  wezterm) exec "$term" start -- "$@" ;;
  xterm) exec "$term" -e "$@" ;;
esac
EOF
  chmod 0755 -- "$tmp"
  if ! mv -f -- "$tmp" "$TERM_SHIM"; then
    rm -f -- "$tmp"
    warn "could not write $TERM_SHIM"
    return 0
  fi
  info "installed terminal shim: $TERM_SHIM"

  local found=""
  for term in konsole kgx xfce4-terminal kitty alacritty foot wezterm xterm; do
    if command -v "$term" >/dev/null 2>&1; then
      found=$term
      break
    fi
  done
  if [[ -z "$found" ]]; then
    warn "no terminal emulator found; the NVIDIA Sync Terminal button needs one, e.g. sudo dnf install konsole"
  fi
}

parse_args() {
  while (($# > 0)); do
    case "$1" in
      --deb)
        (($# >= 2)) || die "--deb needs a path"
        DEB_PATH="$2"
        shift 2
        ;;
      --version)
        (($# >= 2)) || die "--version needs a value"
        WANT_VERSION="$2"
        shift 2
        ;;
      --skip-verify)
        SKIP_VERIFY=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "unknown option: $1 (try --help)"
        ;;
    esac
  done

  if [[ -n "$DEB_PATH" && -n "$WANT_VERSION" ]]; then
    die "--deb and --version cannot be used together"
  fi
  if ((SKIP_VERIFY)) && [[ -z "$DEB_PATH" ]]; then
    die "--skip-verify only applies together with --deb"
  fi
}

app_running() {
  pgrep -f "$(re_escape "$APP_DIR")/" >/dev/null 2>&1
}

preflight() {
  [[ "$(id -u)" -ne 0 ]] || die "do not run this as root; it installs into your home directory and needs no sudo"

  [[ "$(uname -m)" == "x86_64" ]] || die "NVIDIA Sync is only published for x86_64; this machine is $(uname -m)"

  if ! command -v ar >/dev/null 2>&1; then
    die "'ar' not found. Install binutils first:  sudo dnf install binutils"
  fi

  local cmd
  for cmd in tar sha256sum curl awk sed sort rpm pgrep; do
    command -v "$cmd" >/dev/null 2>&1 || die "required command not found: $cmd"
  done

  local pkg missing=()
  for pkg in "${RUNTIME_RPMS[@]}"; do
    if ! rpm -q --quiet "$pkg"; then
      missing+=("$pkg")
    fi
  done
  if ((${#missing[@]} > 0)); then
    printf 'error: missing runtime packages: %s\n' "${missing[*]}" >&2
    printf 'Install them, then re-run this script:\n  sudo dnf install %s\n' "${missing[*]}" >&2
    exit 1
  fi

  if app_running; then
    die "NVIDIA Sync is running from $APP_DIR. Quit it (tray icon, then Quit) and re-run this script"
  fi

  if [[ -e "$BIN_LINK" || -L "$BIN_LINK" ]]; then
    if [[ ! -L "$BIN_LINK" || "$(readlink "$BIN_LINK")" != "$LAUNCHER" ]]; then
      die "$BIN_LINK already exists and is not a link to this install; move it aside and re-run"
    fi
  fi
}

# Writes $WORK/index.tsv with one line per nvidia-sync entry:
#   version<TAB>filename<TAB>sha256
fetch_index() {
  curl -fsSL --retry 2 --connect-timeout 20 -o "$WORK/Packages" "$INDEX_URL" || return 1
  awk -v OFS='\t' '
    BEGIN { RS = ""; FS = "\n" }
    {
      pkg = ""; ver = ""; file = ""; sha = ""
      for (i = 1; i <= NF; i++) {
        line = $i
        sub(/\r$/, "", line)
        if (line ~ /^Package: /)       pkg  = substr(line, 10)
        else if (line ~ /^Version: /)  ver  = substr(line, 10)
        else if (line ~ /^Filename: /) file = substr(line, 11)
        else if (line ~ /^SHA256: /)   sha  = substr(line, 9)
      }
      if (pkg == "nvidia-sync" && ver != "" && file != "" && sha != "") {
        print ver, file, sha
      }
    }' "$WORK/Packages" > "$WORK/index.tsv" || return 1
  [[ -s "$WORK/index.tsv" ]]
}

main() {
  parse_args "$@"
  preflight

  # Work next to the install location rather than in /tmp: on Fedora /tmp is
  # RAM-backed, the unpacked app is several hundred MB, and staying on the
  # same filesystem lets the app directory be moved into place instead of
  # copied.
  mkdir -p "$BASE_DIR"
  WORK="$(mktemp -d "$BASE_DIR/.work.XXXXXX")"

  local deb
  if [[ -n "$DEB_PATH" ]]; then
    [[ -f "$DEB_PATH" ]] || die "no such file: $DEB_PATH"
    deb="$(readlink -f -- "$DEB_PATH")"
    if ((SKIP_VERIFY)); then
      warn "--skip-verify: not checking the .deb against NVIDIA's index"
    else
      fetch_index || die "cannot verify $DEB_PATH: NVIDIA's package index ($INDEX_URL) is unreachable or has no nvidia-sync entries. Retry when online, or pass --skip-verify if you trust this file"
      local actual matched
      actual="$(sha256sum -- "$deb" | awk '{print $1}')"
      matched="$(awk -F'\t' -v h="$actual" '$3 == h { print $1; exit }' "$WORK/index.tsv")"
      [[ -n "$matched" ]] || die "SHA256 of $DEB_PATH ($actual) matches no nvidia-sync entry in NVIDIA's index; refusing to install"
      info "SHA256 matches NVIDIA's index entry for version $matched"
    fi
  else
    fetch_index || die "cannot fetch NVIDIA's package index from $INDEX_URL (offline?)"
    local line
    if [[ -n "$WANT_VERSION" ]]; then
      line="$(awk -F'\t' -v v="$WANT_VERSION" '$1 == v' "$WORK/index.tsv" | tail -n 1)"
      [[ -n "$line" ]] || die "version $WANT_VERSION is not listed in NVIDIA's index"
    else
      line="$(sort -t $'\t' -k1,1V "$WORK/index.tsv" | tail -n 1)"
    fi
    local ver rel sha actual
    IFS=$'\t' read -r ver rel sha <<<"$line"
    info "downloading NVIDIA Sync $ver from NVIDIA's repository"
    curl -fL --retry 3 --connect-timeout 20 -o "$WORK/nvidia-sync.deb" "$REPO_BASE$rel" \
      || die "download failed: $REPO_BASE$rel"
    actual="$(sha256sum "$WORK/nvidia-sync.deb" | awk '{print $1}')"
    [[ "$actual" == "$sha" ]] || die "checksum mismatch for $rel: expected $sha, got $actual"
    info "SHA256 verified against NVIDIA's index"
    deb="$WORK/nvidia-sync.deb"
  fi

  ar t "$deb" | grep -qx 'debian-binary' || die "$deb is not a .deb package"
  local data_member ctrl_member
  data_member="$(ar t "$deb" | grep -E '^data\.tar(\.[A-Za-z0-9]+)?$' | head -n 1)" || true
  ctrl_member="$(ar t "$deb" | grep -E '^control\.tar(\.[A-Za-z0-9]+)?$' | head -n 1)" || true
  [[ -n "$data_member" ]] || die "no data.tar member in $deb"
  [[ -n "$ctrl_member" ]] || die "no control.tar member in $deb"

  mkdir -p "$WORK/deb" "$WORK/ctrl" "$WORK/root"
  (cd "$WORK/deb" && ar x "$deb" "$data_member" "$ctrl_member")
  tar -xf "$WORK/deb/$data_member" -C "$WORK/root"
  tar -xf "$WORK/deb/$ctrl_member" -C "$WORK/ctrl"

  local src_app="$WORK/root/opt/NVIDIA Sync"
  local src_icon="$WORK/root/usr/share/icons/hicolor/512x512/apps/nvidia-sync.png"
  [[ -x "$src_app/nvidia-sync" && -f "$src_app/nvidia-sync.bin" ]] \
    || die "unexpected package layout: opt/NVIDIA Sync/nvidia-sync(.bin) not found"
  [[ -f "$src_app/chrome-sandbox" ]] || die "unexpected package layout: chrome-sandbox not found"
  [[ -f "$src_icon" ]] || die "unexpected package layout: icon not found"

  local pkg_version
  pkg_version="$(awk '/^Version: /{ print substr($0, 10); exit }' "$WORK/ctrl/control")"
  [[ -n "$pkg_version" ]] || die "could not read Version from the package control file"
  info "package version: $pkg_version"

  # Stage the new app next to the final location, then swap it in.
  STAGE="$BASE_DIR/.app.new.$$"
  local old="$BASE_DIR/.app.old.$$"
  info "installing into $APP_DIR"
  mv -- "$src_app" "$STAGE"
  # The package's chrome-sandbox is meant to be setuid root. We cannot make it
  # root-owned, so it is made a plain 0755 file.
  chmod 0755 -- "$STAGE/chrome-sandbox"
  if [[ -e "$APP_DIR" ]]; then
    mv -- "$APP_DIR" "$old"
  fi
  if ! mv -- "$STAGE" "$APP_DIR"; then
    if [[ -e "$old" ]]; then
      mv -- "$old" "$APP_DIR"
    fi
    die "failed to move the new app into place"
  fi
  STAGE=""
  rm -rf -- "$old"

  if unshare --user true 2>/dev/null; then
    info "unprivileged user namespaces work: Chromium's sandbox can run"
  else
    warn "unprivileged user namespaces are unavailable, so Chromium's namespace sandbox cannot start."
    warn "The setuid fallback needs root to set chrome-sandbox to 4755 owned by root, and this installer will not do that."
    warn "NVIDIA Sync may fail to start. Check: sysctl user.max_user_namespaces (should be > 0)."
  fi

  mkdir -p "$BIN_DIR"
  ln -sfn -- "$LAUNCHER" "$BIN_LINK"
  info "launcher: $BIN_LINK -> $LAUNCHER"
  case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) warn "$BIN_DIR is not in your PATH; add it to run 'nvidia-sync' from a shell" ;;
  esac

  install_terminal_shim

  mkdir -p "$(dirname "$ICON_FILE")"
  cp -f -- "$src_icon" "$ICON_FILE"

  # Desktop entry, modelled on the upstream one. The launcher already adds
  # --ozone-platform=x11, so the flag is not repeated here.
  local exec_esc
  exec_esc="$(printf '%s' "$LAUNCHER" | sed -e 's/[\\"$`]/\\&/g')"
  mkdir -p "$(dirname "$DESKTOP_FILE")"
  cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Name=NVIDIA Sync
Comment=NVIDIA Sync is a simple utility that provides automatic SSH tunneling
Exec="$exec_esc" %U
Icon=nvidia-sync
StartupWMClass=NVIDIA Sync
Terminal=false
Type=Application
Categories=Utility;
MimeType=x-scheme-handler/nvsync;
EOF
  if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "$DESKTOP_FILE" || warn "desktop-file-validate reported problems with $DESKTOP_FILE"
  fi

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 \
      || warn "update-desktop-database failed"
  fi
  if command -v xdg-mime >/dev/null 2>&1; then
    xdg-mime default nvidia-sync.desktop x-scheme-handler/nvsync \
      || warn "could not register the nvsync: URL handler"
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -f -t "$DATA_HOME/icons/hicolor" >/dev/null 2>&1 || true
  fi
  if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 >/dev/null 2>&1 || true
  fi

  printf '%s\n' "$pkg_version" > "$VERSION_FILE"

  info "NVIDIA Sync $pkg_version installed"
  printf '  app dir:    %s\n' "$APP_DIR"
  printf '  command:    %s\n' "$BIN_LINK"
  printf '  menu entry: %s\n' "$DESKTOP_FILE"
  printf '  icon:       %s\n' "$ICON_FILE"
  printf 'Start it from the application menu or run: nvidia-sync\n'
  printf 'To update, re-run this script. To remove, run uninstall.sh.\n'
}

main "$@"
