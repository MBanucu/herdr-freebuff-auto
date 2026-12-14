#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr-freebuff-auto"
target="$config_dir/freebuff-herdr.bash"
bashrc="${HOME}/.bashrc"
marker_start="# >>> herdr-freebuff-auto >>>"
marker_end="# <<< herdr-freebuff-auto <<<"

usage() {
  cat <<'EOF'
Usage: ./install.sh [--uninstall]

Installs the freebuff bash hook into
  ${XDG_CONFIG_HOME:-$HOME/.config}/herdr-freebuff-auto/freebuff-herdr.bash
and sources it from ~/.bashrc inside a marked block.

Options:
  --uninstall   Remove the ~/.bashrc block and the installed hook file
  -h, --help    Show this help

Open a new shell (or source ~/.bashrc) after installing. Restart any Freebuff
process that was already running before the hook was installed.
EOF
}

remove_block() {
  local file=$1
  [ -f "$file" ] || return 0
  local tmp
  tmp=$(mktemp)
  awk -v begin="$marker_start" -v end="$marker_end" '
    $0 == begin { skip = 1; next }
    $0 == end { skip = 0; next }
    !skip { print }
  ' "$file" >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

install_hook() {
  install -d "$config_dir"
  install -m 0644 "$repo_dir/freebuff-herdr.bash" "$target"
  touch "$bashrc"
  remove_block "$bashrc"
  {
    printf '%s\n' "$marker_start"
    printf 'if [ -f %q ]; then\n' "$target"
    printf '  . %q\n' "$target"
    printf 'fi\n'
    printf '%s\n' "$marker_end"
  } >>"$bashrc"
  printf 'Installed %s\n' "$target"
  printf 'Added source block to %s\n' "$bashrc"
  printf 'Open a new shell or run: source %s\n' "$bashrc"
  printf 'Restart any already-running Freebuff process to attach the watcher.\n'
}

uninstall_hook() {
  remove_block "$bashrc"
  rm -f "$target"
  rmdir "$config_dir" 2>/dev/null || true
  printf 'Removed the herdr-freebuff-auto hook and %s block from %s\n' "$marker_start" "$bashrc"
}

case "${1:-}" in
  "")
    install_hook
    ;;
  --uninstall)
    uninstall_hook
    ;;
  -h | --help)
    usage
    ;;
  *)
    printf 'Unknown option: %s\n\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac
