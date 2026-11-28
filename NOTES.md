# Notes: what is verified and what is guessed

Built against a shallow clone of `github.com/omacom/omarchy`, branch `quattro`
(November 2026). Paths below are relative to that repo.

## Tried in Omarchy (2026-11-28)

In an Omarchy 4.0 alpha virtual machine (Arch Linux ARM, UTM): the widget
loads from `~/.config/omarchy/plugins/` with its `qs.Commons`/`qs.Ui` imports,
the panel opens under the third-party bar facade, theme colors apply, the
buttons run their commands, `omarchy-shell io.github.alexandersmyslowski.drive-backup toggle|refresh|status`
answers, the "never" and "success" states show, and the Omarchy menu rows
added by `drive-backup omarchy-menu` work. After `omarchy plugin add` the
shell's live reload failed on that alpha image (built-in plugins too, with
"ShellIpc is not a type"); `omarchy-restart-shell` loaded everything.

## Checked

- `omarchy-plugin-validate .` (the repo's own validator, run under bash with
  jq) passes. `manifest.json` is valid JSON, and `node --check Model.js`
  passes.

## Verified from source

- **Manifest keys and layout**: copied from `shell/plugins/panels/dropbox/manifest.json`
  and `panels/tailscale/manifest.json` (`kinds: ["bar-widget"]`,
  `entryPoints.barWidget`, `barWidget.defaults` and `schema` for
  `refreshIntervalSec`, `defaultSection`). Ids starting with `omarchy.` are
  refused by `bin/omarchy-plugin-validate`.
- **Install and enable**: `bin/omarchy-plugin-add` clones into
  `~/.config/omarchy/plugins/<id>/`; a third-party plugin is enabled when its id
  appears in `~/.config/omarchy/shell.json` (`docs/omarchy-shell.md`,
  `manual/32-shell-plugins.md`).
- **One entry point for widget and panel**: Dropbox, Tailscale and Power use
  `Panel` (from `qs.Ui`) with a `BarIconButton` and a `KeyboardPanel` in one
  file, plus a `Service.qml` helper item and a `Model.js`. This plugin follows
  `panels/dropbox/` closely (`Panel.qml`, `Service.qml`, `Model.js`).
- **Theme colors**: `bar.foreground`, `bar.urgent`, `bar.fontFamily` with
  `Commons.Color.*` fallbacks, as in `panels/dropbox/Panel.qml`; these fields
  exist on the third-party bar facade `shell/Ui/PluginBarApi.qml`. The red
  state uses `BarIconButton.active`, which paints in `bar.urgent`
  (`shell/Ui/WidgetButton.qml`, used that way in `bar/widgets/Microphone.qml`).
  The `qs.Commons as Commons` import rule is from `docs/omarchy-shell.md`.
- **Icon plus label in the bar**: `BarIconButton.labelText` with a wider
  `slotSize`, as in `panels/power/Panel.qml`.
- **Running commands**: `Process` with `StdioCollector` for output
  (`panels/dropbox/Service.qml`); `Util.execArgv` for detached argv launches
  (`shell/Commons/Util.qml`).
- **Terminals**: `omarchy-launch-floating-terminal-with-presentation "<command>"`
  through `Util.execArgv`, as in `plugins/agents/Panel.qml`; the same launcher
  is used by `bar/widgets/SystemUpdate.qml`.
- **IPC**: a `ShellIpc` target of the plugin's own id answers
  `omarchy-shell io.github.alexandersmyslowski.drive-backup toggle|refresh|status`, as Dropbox does with
  `manageIpc: false`.
- **Menu**: there is no manifest key for adding menu rows. The menu reads only
  `default/omarchy/omarchy-menu.jsonc` and the user's
  `~/.config/omarchy/extensions/omarchy-menu.jsonc` (`plugins/menu/Menu.qml`,
  `manual/31-dotfiles.md`). The plugin does not edit that file; the README points
  to `drive-backup omarchy-menu`, which adds the rows once on request.
- **PATH**: the session PATH includes `~/.local/bin` (`default/bash/env-bootstrap`).
- **Backup tool**: `status --json` fields and the Waybar rules (36 h stale;
  running, failure, never, stale, success) are from
  `bin/backup-google-drive.sh` (`status_document`, `print_status`) and
  `packaging/linux/drive-backup` in the Linux-edition worktree.

## Guessed or open

- **Exit code 127 for "not installed"**: the status call runs the constant
  script `command -v drive-backup || exit 127; exec drive-backup "$@"`
  in `bash -lc`, with `status --json` as positional arguments. If the command
  exists but its engine is missing, the tool exits 1 with a message; the panel
  shows that message as an error, not the install hint.
- **Terminal strings**: the floating-terminal launcher runs its argument
  through `bash -c`. The strings passed are constants
  (`drive-backup check|log|connect`), never data, so this is the
  same exposure as the built-ins that call it.
- **Glyphs**: Nerd Font Material Design code points (cloud-check U+F0160,
  cloud-sync U+F063F, cloud-alert U+F09E0, cloud-outline U+F0163,
  cloud-off-outline U+F0164) are from memory; a wrong one only looks wrong.
- **One poll per bar**: each monitor's bar builds its own widget, so with two
  monitors the status is read twice per interval (the same happens with
  Dropbox). Cheap, since `status --json` only reads two small state files.
- **Texts are English only**: third-party plugins cannot add keys to Omarchy's
  translation catalog, so the strings live in the QML and in `Model.js`.
- **Plugin id**: `io.github.alexandersmyslowski.drive-backup`, the namespaced form the Omarchy plugin
  marketplace asks for (it was `drive-backup` before the first listing).
- **Product name**: "Drive Backup" sits in `manifest.json` (`name`,
  `barWidget.displayName`) and `Model.js` (`PRODUCT_NAME`), plus the README.
