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
  property real nowSec: Date.now() / 1000

  readonly property string backupState: loaded ? Model.classify(doc, nowSec, lastError) : "unknown"
  // A read failure cannot confirm that the previous backup stopped.
  readonly property bool lastKnownRunning: doc !== null && doc.status === "running"
  readonly property bool busy: statusProcess.running
  readonly property int refreshIntervalSec: intSetting("refreshIntervalSec", 60, 15, 3600)

  // Look in ~/.local/bin without running a login shell so user profile scripts
  // cannot pollute JSON stdout. Exit 69 uniquely signals "not installed" so a
  // missing sub-tool inside drive-backup (exit 127) surfaces as an error.
  readonly property string drivePath: Quickshell.env("HOME") + "/.local/bin:" + Quickshell.env("PATH")
  readonly property var statusCommand: ["bash", "-c",
    'command -v drive-backup >/dev/null 2>&1 || exit 69; exec drive-backup "$@"',
    "bash", "status", "--json"]

  property bool _refreshPending: false
  property bool _statusTimedOut: false

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }

  function intSetting(name, fallback, min, max) {
    var n = parseInt(String(setting(name, fallback)), 10)
    if (!isFinite(n)) n = fallback
    return Math.max(min, Math.min(max, n))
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
    _statusTimedOut = false
    statusProcess.running = true
  }

  // Back up now. Detached, so the backup keeps running if the shell restarts;
  // the engine's own lock refuses a second run.
  function backUpNow() {
    if (!installed || lastKnownRunning) return
    Util.execArgv(["env", "PATH=" + drivePath, Model.COMMAND, "run"])
    kick()
  }

  // Commands that print to a person run in Omarchy's floating terminal, the
  // way built-in plugins do it. Only the fixed subcommand is shell syntax.
  function openTerminal(command) {
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation", Model.terminalCommand(drivePath, command)])
    kick()
  }

  function dryRun() { if (installed) openTerminal("check") }
  function showLog() { if (installed) openTerminal("log") }
  function connectGoogle() { if (installed) openTerminal("connect") }
  // First setup goes to the user's AI agent, which guides them through
  // Google's console. It opens a window of its own, or Omarchy's agents
  // panel when no default agent is chosen yet, so no terminal here.
  function setUp() {
    if (!installed) return
    Util.execArgv(["env", "PATH=" + drivePath, Model.COMMAND, "agent"])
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
    running: root.lastKnownRunning
    onTriggered: root.refresh()
  }

  // Right after an action: poll briefly until the run writes its "running"
  // summary (up to 12 s), then stop early once the running timer takes over.
  Timer {
    id: afterAction
    property int ticks: 0
    interval: 2000
    repeat: true
    onTriggered: {
      ticks += 1
      root.refresh()
      if (ticks >= 6 || root.lastKnownRunning) stop()
    }
  }

  // Guard against a hung status command blocking future refreshes indefinitely.
  Timer {
    id: statusTimeout
    interval: 15000
    repeat: false
    running: statusProcess.running
    onTriggered: {
      if (!statusProcess.running) return
      root._statusTimedOut = true
      killTimeout.restart()
      statusProcess.running = false
      root.nowSec = Date.now() / 1000
      root.installed = true
      root.loaded = true
      root.lastError = "Status check timed out."
    }
  }

  Timer {
    id: killTimeout
    interval: 2000
    onTriggered: if (root._statusTimedOut && statusProcess.running) statusProcess.signal(9)
  }

  Process {
    id: statusProcess
    running: false
    environment: ({ PATH: root.drivePath })
    command: root.statusCommand
    stdout: StdioCollector { id: statusStdout; waitForEnd: true }
    stderr: StdioCollector { id: statusStderr; waitForEnd: true }
    onExited: function(exitCode) {
      killTimeout.stop()
      root.nowSec = Date.now() / 1000
      if (root._statusTimedOut) {
        // Keep the timeout diagnostic, then drain any refresh requested during shutdown.
        root._statusTimedOut = false
      } else if (exitCode === 69) {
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
        root.lastError = Model.statusReadError(statusStderr.text, statusStdout.text)
      }
      if (root._refreshPending) {
        root._refreshPending = false
        Qt.callLater(root.refresh)
      }
    }
  }
}
