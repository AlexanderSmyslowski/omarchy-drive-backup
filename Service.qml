import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "Model.js" as Model

// Talks to the drive-backup command and nothing else. Every call uses a
// fixed argument list; no status field is ever put into a command line, and
// no rclone, token or Google client file is read here.
Item {
  id: root

  property var settings: ({})

  property bool installed: true
  property bool loaded: false
  property var doc: null
  property string lastError: ""
  property string scheduleError: ""
  signal scheduleSaved()
  property real nowSec: Date.now() / 1000

  readonly property string backupState: loaded ? Model.classify(doc, nowSec) : "unknown"
  readonly property bool busy: statusProcess.running
  readonly property bool savingSchedule: scheduleProcess.running
  readonly property bool canChangeSchedule: installed && doc !== null && doc.scheduleCanChange
  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 60, 15, 3600)

  // A login shell finds ~/.local/bin, where the installer puts the command,
  // the same reason Util.execArgv uses `bash -l`. The script is constant;
  // arguments stay positional, and 127 means "not installed".
  readonly property var commandPrefix: ["bash", "-lc",
    'command -v drive-backup >/dev/null 2>&1 || exit 127; exec drive-backup "$@"', "bash"]
  readonly property var statusCommand: commandPrefix.concat(["status", "--json"])

  property bool _refreshPending: false

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function intSetting(name, fallback, min, max) {
    var n = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(n)) n = fallback
    return Math.max(min, Math.min(max, n))
  }

  function elide(value) {
    var s = String(value || "").replace(/\s+/g, " ").trim()
    return s.length > 160 ? s.substring(0, 157) + "…" : s
  }

  function kick() {
    afterAction.ticks = 0
    afterAction.restart()
  }

  function refresh() {
    if (statusProcess.running) {
      _refreshPending = true
      return
    }
    statusProcess.running = true
  }

  // Back up now. Detached, so the backup keeps running if the shell restarts;
  // the engine's own lock refuses a second run.
  function backUpNow() {
    if (!installed || backupState === "running") return
    Util.execArgv(["drive-backup", "run"])
    kick()
  }

  // Commands that print to a person run in Omarchy's floating terminal, the
  // way built-in plugins do it. The strings are constants.
  function openTerminal(command) {
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation", command])
    kick()
  }

  function setSchedule(mode) {
    if (!canChangeSchedule || savingSchedule || backupState === "running") return
    if (mode !== "manual" && mode !== "hourly" && mode !== "daily") return
    scheduleError = ""
    scheduleProcess.command = commandPrefix.concat(["schedule", mode])
    scheduleProcess.running = true
  }

  function dryRun() { if (installed) openTerminal("drive-backup check") }
  function showLog() { if (installed) openTerminal("drive-backup log") }
  function connectGoogle() { if (installed) openTerminal("drive-backup connect") }
  // First setup goes to the user's AI agent, which guides them through
  // Google's console. It opens a window of its own, or Omarchy's agents
  // panel when no default agent is chosen yet, so no terminal here.
  function setUp() {
    if (!installed) return
    Util.execArgv(["drive-backup", "agent"])
    kick()
  }

  Timer {
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  // While a backup runs, look more often so the end shows up promptly.
  Timer {
    interval: 10000
    repeat: true
    running: root.backupState === "running"
    onTriggered: root.refresh()
  }

  // Right after an action: once soon, and once more when a run has had time
  // to write its "running" summary.
  Timer {
    id: afterAction
    property int ticks: 0
    interval: 2000
    repeat: true
    onTriggered: {
      ticks += 1
      root.refresh()
      if (ticks >= 3) stop()
    }
  }

  Process {
    id: scheduleProcess
    running: false
    stdout: StdioCollector { id: scheduleStdout; waitForEnd: true }
    stderr: StdioCollector { id: scheduleStderr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.scheduleSaved()
      } else {
        root.scheduleError = root.elide(scheduleStderr.text || scheduleStdout.text || "Could not change the schedule.")
      }
      root.refresh()
    }
  }

  Process {
    id: statusProcess
    running: false
    command: root.statusCommand
    stdout: StdioCollector { id: statusStdout; waitForEnd: true }
    stderr: StdioCollector { id: statusStderr; waitForEnd: true }
    onExited: function(exitCode) {
      root.nowSec = Date.now() / 1000
      if (exitCode === 127) {
        root.installed = false
        root.loaded = true
        root.doc = null
        root.lastError = ""
      } else if (exitCode === 0) {
        var parsed = Model.parseStatus(statusStdout.text)
        root.installed = true
        root.loaded = true
        if (parsed.ok) {
          root.doc = parsed
          root.lastError = ""
        } else {
          root.lastError = "Could not read the backup status."
        }
      } else {
        root.installed = true
        root.loaded = true
        root.lastError = root.elide(statusStderr.text || statusStdout.text || "Status check failed.")
      }
      if (root._refreshPending) {
        root._refreshPending = false
        Qt.callLater(root.refresh)
      }
    }
  }
}
