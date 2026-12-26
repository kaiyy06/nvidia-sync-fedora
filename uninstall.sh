#!/usr/bin/env bash
#
# uninstall.sh - remove what install.sh created. Runs as your user, no root.
set -euo pipefail

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BASE_DIR="$DATA_HOME/nvidia-sync"
APP_DIR="$BASE_DIR/app"
LAUNCHER="$APP_DIR/nvidia-sync"
VERSION_FILE="$BASE_DIR/VERSION"
ICON_FILE="$DATA_HOME/icons/hicolor/512x512/apps/nvidia-sync.png"
DESKTOP_FILE="$DATA_HOME/applications/nvidia-sync.desktop"
BIN_LINK="$HOME/.local/bin/nvidia-sync"
TERM_SHIM="$HOME/.local/bin/xdg-terminal-exec"
MIMEAPPS="$CONFIG_HOME/mimeapps.list"
VENDOR_CONFIG="$CONFIG_HOME/NVIDIA/Sync"
PURGE=0

info() { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: uninstall.sh [--purge]

Removes NVIDIA Sync installed by install.sh: the app directory, the
~/.local/bin/nvidia-sync link, the terminal shim (if install.sh wrote one), the
menu entry, the icon, and the nvsync: URL handler registration. Your NVIDIA
Sync settings are kept.

Options:
  --purge    Also delete ~/.config/NVIDIA/Sync (settings and saved state).
  -h, --help Show this help and exit.
EOF
}

re_escape() {
  printf '%s' "$1" | sed -e 's/[][\.*^$+?(){}|]/\\&/g'
}

app_pattern() {
  printf '%s/' "$(re_escape "$APP_DIR")"
}

any_running() {
  pgrep -f "$(app_pattern)" >/dev/null 2>&1 || pgrep -f '(^|/)nvsync-' >/dev/null 2>&1
}

stop_app() {
  any_running || return 0
  info "stopping running NVIDIA Sync processes"
  pkill -TERM -f "$(app_pattern)" 2>/dev/null || true
  pkill -TERM -f '(^|/)nvsync-' 2>/dev/null || true
  local _
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    any_running || return 0
    sleep 1
  done
  warn "processes did not exit after SIGTERM; sending SIGKILL"
  pkill -KILL -f "$(app_pattern)" 2>/dev/null || true
  pkill -KILL -f '(^|/)nvsync-' 2>/dev/null || true
  sleep 1
  any_running && die "NVIDIA Sync processes are still running; kill them manually and re-run"
  return 0
}

remove_path() {
  if [[ -e "$1" || -L "$1" ]]; then
    rm -rf -- "$1"
    info "removed $1"
  fi
}

parse_args() {
  while (($# > 0)); do
    case "$1" in
      --purge) PURGE=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) die "unknown option: $1 (try --help)" ;;
    esac
  done
}

main() {
  parse_args "$@"
  [[ "$(id -u)" -ne 0 ]] || die "do not run this as root"

  stop_app

  if [[ -L "$BIN_LINK" && "$(readlink "$BIN_LINK")" == "$LAUNCHER" ]]; then
    remove_path "$BIN_LINK"
  elif [[ -e "$BIN_LINK" || -L "$BIN_LINK" ]]; then
    warn "$BIN_LINK is not a link to this install; leaving it alone"
  fi

  if [[ -f "$TERM_SHIM" && ! -L "$TERM_SHIM" ]] && grep -qxF -- '# nvidia-sync-fedora: terminal shim' "$TERM_SHIM"; then
    remove_path "$TERM_SHIM"
  elif [[ -e "$TERM_SHIM" || -L "$TERM_SHIM" ]]; then
    warn "$TERM_SHIM is not the nvidia-sync-fedora terminal shim; leaving it alone"
  fi

  remove_path "$DESKTOP_FILE"
  remove_path "$ICON_FILE"
  remove_path "$APP_DIR"
  remove_path "$VERSION_FILE"
  # Leftovers from an interrupted install.sh run.
  local leftover
  for leftover in "$BASE_DIR"/.work.* "$BASE_DIR"/.app.new.* "$BASE_DIR"/.app.old.*; do
    if [[ -e "$leftover" ]]; then
      remove_path "$leftover"
    fi
  done
  rmdir -- "$BASE_DIR" 2>/dev/null || true

  if [[ -f "$MIMEAPPS" ]] && grep -q '^x-scheme-handler/nvsync=nvidia-sync\.desktop;\{0,1\}$' "$MIMEAPPS"; then
    sed -i '/^x-scheme-handler\/nvsync=nvidia-sync\.desktop;\{0,1\}$/d' "$MIMEAPPS"
    info "removed the nvsync: handler entry from $MIMEAPPS"
  fi

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 || warn "update-desktop-database failed"
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -q -f -t "$DATA_HOME/icons/hicolor" >/dev/null 2>&1 || true
  fi
  if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 >/dev/null 2>&1 || true
  fi

  if ((PURGE)); then
    remove_path "$VENDOR_CONFIG"
    rmdir -- "$CONFIG_HOME/NVIDIA" 2>/dev/null || true
  elif [[ -d "$VENDOR_CONFIG" ]]; then
    info "kept $VENDOR_CONFIG (use --purge to delete it)"
  fi

  info "NVIDIA Sync uninstalled"
}

main "$@"
