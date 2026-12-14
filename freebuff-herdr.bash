# shellcheck shell=bash
# Source this file from an interactive bash shell (for example ~/.bashrc).
#
# Wraps `freebuff` so a manual launch inside a Herdr pane gets the same live
# agent status as a pane opened by the jond34/herdr-freebuff plugin.

freebuff() {
  if [ "${HERDR_ENV:-}" != "1" ] || [ -z "${HERDR_PANE_ID:-}" ]; then
    command freebuff "$@"
    return
  fi

  local freebuff_bin node_bin watcher candidate arg start_source
  local config_dir
  local -a watcher_candidates
  freebuff_bin=$(type -P freebuff) || {
    echo "freebuff: command not found" >&2
    return 127
  }
  node_bin=$(type -P node) || true
  watcher=""
  config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
  watcher_candidates=(
    "$config_dir"/herdr/plugins/github-installations/freebuff.integration-*/*/checkout/scripts/status-watcher.js
  )
  for candidate in "${watcher_candidates[@]}"; do
    if [ -f "$candidate" ]; then
      watcher="$candidate"
      break
    fi
  done
  if [ -z "$node_bin" ] || [ -z "$watcher" ]; then
    command freebuff "$@"
    return
  fi

  start_source="startup"
  for arg in "$@"; do
    case "$arg" in
      --continue | --continue=*) start_source="resume" ;;
    esac
  done

  # The child shell keeps the PID of bash -c after exec, matching the launcher
  # PID the watcher expects. It starts the watcher in the background first.
  command bash -c '
    export FREEBUFF_SESSION_START_SOURCE=$1
    shift
    watcher=$1
    node_bin=$2
    pane_id=$3
    shift 3
    "$node_bin" "$watcher" "$$" "$pane_id" >/dev/null 2>&1 &
    exec "$@"
  ' _ "$start_source" "$watcher" "$node_bin" "$HERDR_PANE_ID" "$freebuff_bin" "$@"
}
