# herdr-freebuff-auto

Legacy companion hook for showing Freebuff live status in stock Herdr 0.9.5.

> **Native Freebuff support is available in the Herdr fork.**
> [MBanucu/herdr](https://github.com/MBanucu/herdr) `master` (PR
> [#14](https://github.com/MBanucu/herdr/pull/14), manifest `2026.12.15.2`)
> detects Freebuff natively and includes built-in `idle` / `working` /
> `blocked` screen-state rules. It supports `herdr agent prompt` (including
> `--wait --until idle`), `herdr agent send-keys`, and `herdr agent explain`
> with **no plugin and no shell hook**.
>
> Build `MBanucu/herdr@master` or use the fork package to get native support.
> This repository's hook and the
> [jond34/herdr-freebuff](https://github.com/jond34/herdr-freebuff) plugin are
> **not needed** with the fork. The NixOS configuration that previously used
> this hook has removed both.
>
> This repo remains an optional legacy fallback for **status visibility only**
> on stock Herdr 0.9.5.

On stock Herdr 0.9.5, the
[herdr-freebuff](https://github.com/jond34/herdr-freebuff) plugin reports live
agent state for panes it opens, but a `freebuff` you start yourself in a normal
shell has no watcher attached. Stock Herdr 0.9.5 cannot detect Freebuff from
the foreground command because `freebuff` is not in its built-in agent list.

This companion hook adds live status for manual launches. It wraps the
`freebuff` shell command: when running inside Herdr, it starts the plugin's
`status-watcher.js` alongside Freebuff and then `exec`s the real CLI.

## Stock 0.9.5: status visibility vs. promptability

With stock Herdr 0.9.5, this hook provides **status visibility only**: the pane
shows the `freebuff` label and live state, but Herdr's closed list of built-in
agent kinds does not include Freebuff. As a result, `herdr agent prompt`,
`herdr agent send-keys`, `herdr agent start --kind`, and `herdr agent explain`
reject the pane (the same limits the [herdr-freebuff
plugin](https://github.com/jond34/herdr-freebuff#limits) documents).

For native detection, state, and promptability, use the fork
[MBanucu/herdr](https://github.com/MBanucu/herdr) `master` (manifest
`2026.12.15.2`):

```bash
git clone https://github.com/MBanucu/herdr
cd herdr
cargo build --release
```

The fork adds built-in `Agent::Freebuff` recognition, Linux Node-wrapper
detection for `node .../freebuff`, and screen-state rules for startup/working,
idle, and ask-user blocked dialogs. No plugin or hook is needed with the fork.

## Requirements

### Native fork (recommended)

- [MBanucu/herdr](https://github.com/MBanucu/herdr) `master` (manifest
  `2026.12.15.2` or newer)
- Freebuff CLI on `PATH`
- No plugin, no hook, and no Node watcher

### Legacy hook (stock Herdr 0.9.5, status visibility only)

- Bash (interactive shell)
- [Herdr](https://github.com/herdrdev/herdr) 0.9.5 with the
  [jond34/herdr-freebuff](https://github.com/jond34/herdr-freebuff) plugin
  installed (the hook uses the plugin's status watcher)
- Node.js on `PATH` (the watcher runs on Node)
- Freebuff CLI on `PATH`

## How it works

When you run `freebuff ...` inside a Herdr pane (`HERDR_ENV=1` and
`HERDR_PANE_ID` set), the shell function:

1. Locates the Freebuff plugin's `scripts/status-watcher.js` under
   `${XDG_CONFIG_HOME:-$HOME/.config}/herdr/plugins/github-installations/`.
2. Starts the watcher in the background with the Freebuff launcher PID and the
   current Herdr pane ID.
3. `exec`s the real `freebuff` binary with your arguments.

The watcher reports `idle`, `working`, and `blocked` to Herdr, binds the chat
session for restore, and releases the agent when Freebuff exits. `--continue`
and `--continue=<id>` are reported as a resumed session.

Outside Herdr, or if Node or the plugin watcher cannot be found, it transparently
falls back to running `freebuff` normally.

## Install

Only needed for the legacy stock 0.9.5 fallback; skip this if you use the
native fork.

### Bash installer

```bash
./install.sh
```

This copies `freebuff-herdr.bash` to
`${XDG_CONFIG_HOME:-$HOME/.config}/herdr-freebuff-auto/` and adds a marked
source block to `~/.bashrc`. Re-running it is idempotent. To remove it:

```bash
./install.sh --uninstall
```

### Home Manager (flake)

```nix
{
  inputs.herdr-freebuff-auto.url = "github:MBanucu/herdr-freebuff-auto";

  # pure Home Manager configuration
  imports = [ inputs.herdr-freebuff-auto.homeManagerModules.default ];

  programs.herdr-freebuff-auto.enable = true;
}
```

For a NixOS configuration with Home Manager:

```nix
{
  inputs.herdr-freebuff-auto.url = "github:MBanucu/herdr-freebuff-auto";

  home-manager.sharedModules = [
    inputs.herdr-freebuff-auto.homeManagerModules.default
  ];
}
```

and in your Home Manager user configuration:

```nix
programs.herdr-freebuff-auto.enable = true;
```

### Home Manager (path import)

```nix
{
  imports = [ /path/to/herdr-freebuff-auto/home-manager.nix ];
  programs.herdr-freebuff-auto.enable = true;
}
```

### Manual

Add this line to `~/.bashrc` (or source the file from your shell config):

```bash
source /path/to/herdr-freebuff-auto/freebuff-herdr.bash
```

## After installing the legacy hook

Open a new shell/pane, or run `source ~/.bashrc` in an existing shell. Any
Freebuff process that was already running before installing the hook must be
restarted so the watcher can attach.

Then simply run Freebuff in a Herdr pane as usual:

```bash
freebuff
```

It should now appear under `herdr agent list` with live status, just like a
Freebuff pane opened through the plugin.

If you switch to the native fork, remove this hook (`./install.sh --uninstall`
or remove the Home Manager module) and uninstall the herdr-freebuff plugin.
Restart the Herdr server so the new binary takes effect.

## Development

Run the tests:

```bash
bash tests/run.sh
```

The tests use stub `node` and `freebuff` commands to verify watcher launch,
PID matching (so the watcher binds the right chat), argument forwarding,
resume detection, fallbacks, and the installer/uninstaller.

## Notes and limitations

- Native support lives in the [MBanucu/herdr](https://github.com/MBanucu/herdr)
  fork (`master`, manifest `2026.12.15.2`): native detection and
  idle/working/blocked (ask-user) states work without any plugin or hook.
  Permission, plan-approval, trust/onboarding, and error dialogs are not yet
  classified in the bundled manifest.
- Stock Herdr 0.9.5 with this hook is status-visibility only; it does not make
  panes promptable.
- The hook is a Bash function, so it applies to interactive Bash shells where
  `~/.bashrc` (or the sourced hook) is loaded.
- It depends on the jond34/herdr-freebuff plugin layout for
  `status-watcher.js`. If the plugin is not installed or changes its layout,
  Freebuff still runs normally, just without live Herdr status.
- Plugin-opened Freebuff panes continue to be handled by the plugin itself.
- Not affiliated with Herdr or the herdr-freebuff plugin.

## License

MIT. See [LICENSE](LICENSE).
