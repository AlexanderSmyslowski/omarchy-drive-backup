# Drive Backup for Omarchy

A small [Omarchy](https://omarchy.org) 4 shell plugin that shows the state of
your Google Drive backup in the bar and gives you the common actions in a
panel. It is a front end for the Linux edition of
[drive-backup](https://github.com/AlexanderSmyslowski/gdrive-tiger-backup);
it does no backing up of its own.

![Drive Backup panel in the Omarchy bar](preview.png)

## What it shows

**Bar:** a cloud icon and the hours since the last successful backup, using
the same rules as the tool's Waybar module:

| State   | When                                   | Bar           |
|---------|----------------------------------------|---------------|
| success | last success less than 36 hours ago    | cloud-check, `3h` |
| running | a backup is running                    | cloud-sync    |
| failure | the last run failed                    | cloud-alert in the theme's urgent color |
| stale   | last success 36 hours ago or more      | cloud-alert in the theme's urgent color |
| never   | no successful backup yet               | cloud-outline |

It checks `drive-backup status --json` every 60 seconds (configurable
with the widget setting `refreshIntervalSec`), every 10 seconds while a
backup runs, and right after you start an action. Left click opens the panel,
right click refreshes.

**Panel:** state, last run, last success, schedule, and every destination with
its last success. Buttons:

- **Change schedule** switches between every hour, daily from 20:00 with
  catch-up, and manual only. The panel shows the effective Linux timer setting.
  This control appears when the installed Drive Backup command supports it.
- **Back up now** runs `drive-backup run` in the background.
- **Dry run** opens a terminal with `drive-backup check`.
- **Show log** opens a terminal with `drive-backup log`.
- **Connect Google** opens a terminal with `drive-backup connect`.
- **Set up with my agent** (only before the first backup) runs
  `drive-backup agent`: your default Omarchy agent walks you through
  Google's console one page at a time and does the rest (connect, choose the
  disk, dry run). Without a default agent the terminal shows the task to give
  any agent; `drive-backup setup` is the manual way.

The panel works with the keyboard as well: arrows or `j`/`k` move between the
buttons, Return runs one, `r` refreshes, Esc closes.

If the command is not installed, the panel shows the install commands instead.

## Requirements

- Omarchy 4 ("Quattro") with its Quickshell-based shell
- the drive-backup Linux edition, installed and set up:

  ```bash
  git clone https://github.com/AlexanderSmyslowski/gdrive-tiger-backup.git &&
    git -C gdrive-tiger-backup checkout --detach e6b54962ebb68c0e0760af227ac4f2e1cf9f4b24 &&
    gdrive-tiger-backup/packaging/linux/install.sh
  drive-backup agent     # or by hand: drive-backup setup
  ```

  The checkout pins the exact commit of release v2.11.1, which this plugin version was tested with, so
  you run reviewed code. The installer puts the command into `~/.local/bin`. See its
  `docs/linux.md` for details.

## Install

```bash
omarchy plugin add https://github.com/AlexanderSmyslowski/omarchy-drive-backup.git --enable
```

If the cloud icon does not appear, run `omarchy-restart-shell`. On an Omarchy
4.0 alpha image the shell's live reload after `plugin add` also failed for
built-in plugins; a restart loaded everything.

Omarchy asks where in the bar the widget should go (default: right). Later:

```bash
omarchy plugin update io.github.alexandersmyslowski.drive-backup
omarchy plugin remove io.github.alexandersmyslowski.drive-backup
```

## Optional: Omarchy menu entry

Omarchy plugins cannot add menu rows themselves; the menu reads only Omarchy's
own file and your `~/.config/omarchy/extensions/omarchy-menu.jsonc`. Run once:

```bash
drive-backup omarchy-menu
```

It adds a "Drive Backup" submenu (Show Status, Back Up Now, Dry Run, Show Log)
to your file, keeps everything else in it and never adds the rows twice.
"Show Status" opens the panel under the bar widget, so the widget has to be on
the bar.

## What it does not do

- It never reads your rclone configuration, Google tokens, or the Google
  client JSON. It only runs `drive-backup` with fixed arguments
  (`status --json`, `run`, `check`, `log`, `connect`, `agent`) and never
  builds a command line from status data.
- It does not install, update, or configure the backup tool.
- Pausing and resuming a backup in progress are not available from this panel.
- It sends nothing anywhere. Destination paths are shown in the panel only.

Like every Omarchy plugin, it runs unsandboxed inside the `omarchy-shell`
process with your user's rights. Read the code before enabling it; it is four
small files (`manifest.json`, `Panel.qml`, `Service.qml`, `Model.js`).

Tried on 2026-11-28 in an Omarchy 4 virtual machine (Arch Linux ARM): bar
widget, panel, buttons, `omarchy-shell io.github.alexandersmyslowski.drive-backup …` and the Omarchy menu
entry, with a real backup of a small Google Drive.

MIT licensed, see [LICENSE](LICENSE).
