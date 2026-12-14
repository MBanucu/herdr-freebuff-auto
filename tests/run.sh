#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

bin="$work/bin"
log="$work/log"
config="$work/config"
mkdir -p "$bin" "$config/herdr/plugins/github-installations/freebuff.integration-test/123-0/checkout/scripts"
: >"$config/herdr/plugins/github-installations/freebuff.integration-test/123-0/checkout/scripts/status-watcher.js"
watcher="$config/herdr/plugins/github-installations/freebuff.integration-test/123-0/checkout/scripts/status-watcher.js"

cat >"$bin/node" <<'EOF'
#!/bin/sh
printf 'node\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "${FREEBUFF_SESSION_START_SOURCE:-}" >> "$FB_TEST_LOG"
EOF
cat >"$bin/freebuff" <<'EOF'
#!/bin/sh
printf 'freebuff\t%s\t%s\t%s\n' "$$" "${FREEBUFF_SESSION_START_SOURCE:-}" "$*" >> "$FB_TEST_LOG"
EOF
chmod +x "$bin/node" "$bin/freebuff"

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

wait_for_lines() {
  local want=$1 i
  for ((i = 0; i < 200; i++)); do
    if [ -f "$log" ] && [ "$(wc -l <"$log")" -ge "$want" ]; then
      return 0
    fi
    sleep 0.01
  done
  return 1
}

run_wrapped() {
  local herdr_env=$1
  local pane_id=$2
  local config_home=$3
  shift 3
  (
    export PATH="$bin:$PATH"
    export XDG_CONFIG_HOME="$config_home"
    export FB_TEST_LOG="$log"
    if [ "$herdr_env" = 1 ]; then
      export HERDR_ENV=1
      export HERDR_PANE_ID="$pane_id"
    else
      unset HERDR_ENV HERDR_PANE_ID
    fi
    . "$repo_dir/freebuff-herdr.bash"
    freebuff "$@"
  )
}

start_case() {
  : >"$log"
}

# 1. Inside Herdr without arguments: starts watcher and execs freebuff.
start_case
run_wrapped 1 w1:p99 "$config"
wait_for_lines 2 || fail "watcher or freebuff did not launch"
freebuff_line=$(grep '^freebuff' "$log" || true)
node_line=$(grep '^node' "$log" || true)
[ -n "$freebuff_line" ] || fail "freebuff did not run"
[ -n "$node_line" ] || fail "watcher did not start"
freebuff_pid=$(printf '%s\n' "$freebuff_line" | cut -f2)
node_pid=$(printf '%s\n' "$node_line" | cut -f3)
[ "$freebuff_pid" = "$node_pid" ] || fail "watcher PID ($node_pid) != freebuff PID ($freebuff_pid)"
[ "$(printf '%s\n' "$node_line" | cut -f2)" = "$watcher" ] || fail "watcher path mismatch"
[ "$(printf '%s\n' "$node_line" | cut -f4)" = "w1:p99" ] || fail "watcher pane id mismatch"
[ "$(printf '%s\n' "$node_line" | cut -f5)" = "startup" ] || fail "watcher start source should be startup"
[ "$(printf '%s\n' "$freebuff_line" | cut -f4)" = "" ] || fail "freebuff got unexpected args"
printf 'PASS inside Herdr with no arguments\n'

# 2. --continue marks the session as resumed.
start_case
run_wrapped 1 w1:p99 "$config" --continue abc
wait_for_lines 2 || fail "watcher or freebuff did not launch for --continue"
[ "$(grep '^node' "$log" | cut -f5)" = "resume" ] || fail "--continue did not set resume start source"
[ "$(grep '^freebuff' "$log" | cut -f4)" = "--continue abc" ] || fail "--continue args not forwarded"
printf 'PASS --continue args and resume source\n'

# 3. --continue=<id> also marks resume.
start_case
run_wrapped 1 w1:p99 "$config" --continue=xyz
wait_for_lines 2 || fail "watcher or freebuff did not launch for --continue=xyz"
[ "$(grep '^node' "$log" | cut -f5)" = "resume" ] || fail "--continue= did not set resume start source"
[ "$(grep '^freebuff' "$log" | cut -f4)" = "--continue=xyz" ] || fail "--continue= args not forwarded"
printf 'PASS --continue=<id> resume source\n'

# 4. Other arguments are forwarded and keep startup source.
start_case
run_wrapped 1 w1:p99 "$config" --cwd /tmp
wait_for_lines 2 || fail "watcher or freebuff did not launch for other args"
[ "$(grep '^node' "$log" | cut -f5)" = "startup" ] || fail "other args changed start source"
[ "$(grep '^freebuff' "$log" | cut -f4)" = "--cwd /tmp" ] || fail "other args not forwarded"
printf 'PASS other arguments forwarded\n'

# 5. Outside Herdr only freebuff runs.
start_case
run_wrapped 0 "" "$config" hello world
wait_for_lines 1 || fail "freebuff did not run outside Herdr"
sleep 0.05
[ "$(wc -l <"$log")" -eq 1 ] || fail "watcher should not start outside Herdr"
[ "$(grep '^freebuff' "$log" | cut -f4)" = "hello world" ] || fail "outside Herdr args not forwarded"
grep -q '^node' "$log" && fail "node watcher ran outside Herdr"
printf 'PASS outside Herdr fallback\n'

# 6. Missing plugin watcher falls back to plain freebuff.
start_case
run_wrapped 1 w1:p99 "$work/no-plugin" plain-arg
wait_for_lines 1 || fail "freebuff did not run without a watcher"
sleep 0.05
[ "$(wc -l <"$log")" -eq 1 ] || fail "watcher should not start without plugin files"
grep -q '^node' "$log" && fail "node watcher ran without plugin files"
printf 'PASS missing watcher fallback\n'

# 7. Installer is idempotent and removable.
home="$work/home"
mkdir -p "$home"
HOME="$home" XDG_CONFIG_HOME="$work/install-config" bash "$repo_dir/install.sh" >/dev/null
HOME="$home" XDG_CONFIG_HOME="$work/install-config" bash "$repo_dir/install.sh" >/dev/null
grep -c '^# >>> herdr-freebuff-auto >>>$' "$home/.bashrc" | grep -qx 1 || fail "installer duplicated marker block"
grep -q 'freebuff-herdr.bash' "$home/.bashrc" || fail "installer did not source hook"
bash -n "$home/.bashrc" || fail "installed bashrc has a syntax error"
HOME="$home" XDG_CONFIG_HOME="$work/install-config" bash -ic 'type freebuff >/dev/null 2>&1' 2>/dev/null || fail "installed hook not available in bash"
HOME="$home" XDG_CONFIG_HOME="$work/install-config" bash "$repo_dir/install.sh" --uninstall >/dev/null
! grep -q 'herdr-freebuff-auto' "$home/.bashrc" || fail "uninstaller left marker or source line"
[ ! -e "$work/install-config/herdr-freebuff-auto/freebuff-herdr.bash" ] || fail "uninstaller left hook file"
printf 'PASS installer install/uninstall\n'

printf 'All tests passed.\n'
