import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Bar widget plus its drop-down panel, laid out like the built-in Dropbox
// widget (shell/plugins/panels/dropbox/Panel.qml in Omarchy).
Panel {
  id: root
  moduleName: "drive-backup"
  ipcTarget: "io.github.alexandersmyslowski.drive-backup"
  manageIpc: false

  property bool cursorActive: false
  property int actionIndex: 0
  property bool scheduleOpen: false

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  readonly property string backupState: backup.backupState
  readonly property bool alert: backup.installed && Model.isAlert(backupState)
  readonly property string barLabel: backup.installed && !vertical ? Model.barLabel(backup.doc, backup.nowSec) : ""
  readonly property bool vertical: bar ? bar.vertical : false

  readonly property bool scheduleEditable: backup.canChangeSchedule && !backup.savingSchedule && backupState !== "running"

  function scheduleMark(mode) {
    return backup.doc && backup.doc.schedule === mode ? "✓" : "○"
  }

  // Actions in panel order; `when` hides one, `enabled` dims it.
  readonly property var actions: [
    { key: "schedule", label: backup.savingSchedule ? "Saving schedule…" : "Change schedule", icon: "󰃭", when: backup.canChangeSchedule, enabled: scheduleEditable },
    { key: "schedule-hourly", label: "Every hour", icon: scheduleMark("hourly"), when: scheduleOpen && backup.canChangeSchedule, enabled: scheduleEditable },
    { key: "schedule-daily", label: "Daily from 20:00", icon: scheduleMark("daily"), when: scheduleOpen && backup.canChangeSchedule, enabled: scheduleEditable },
    { key: "schedule-manual", label: "Manual only", icon: scheduleMark("manual"), when: scheduleOpen && backup.canChangeSchedule, enabled: scheduleEditable },
    { key: "run", label: "Back up now", icon: "󰅧", when: true, enabled: backupState !== "running" },
    { key: "check", label: "Dry run", icon: "󰈈", when: true, enabled: true },
    { key: "log", label: "Show log", icon: "󰦪", when: true, enabled: true },
    { key: "connect", label: "Connect Google", icon: "󰌋", when: true, enabled: backupState !== "running" },
    { key: "setup", label: "Set up with my agent", icon: "󰒓", when: backupState === "never", enabled: backupState !== "running" }
  ].filter(function(a) { return a.when })

  function runAction(key) {
    if (key === "schedule") {
      scheduleOpen = !scheduleOpen
      return
    }
    if (key.indexOf("schedule-") === 0) {
      backup.setSchedule(key.slice("schedule-".length))
      return
    }
    if (key === "run") backup.backUpNow()
    else if (key === "check") backup.dryRun()
    else if (key === "log") backup.showLog()
    else if (key === "connect") backup.connectGoogle()
    else if (key === "setup") backup.setUp()
    // Terminal actions hand the keyboard to the new window.
    if (key !== "run") root.close()
  }

  function moveCursor(dy) {
    if (!backup.installed || actions.length === 0) return
    actionIndex = Math.max(0, Math.min(actions.length - 1, actionIndex + dy))
  }

  function activateCursor() {
    if (!backup.installed || actions.length === 0) return
    var a = actions[Math.max(0, Math.min(actionIndex, actions.length - 1))]
    if (a.enabled) runAction(a.key)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onOpenedChanged: if (opened) {
    cursorActive = false
    actionIndex = 0
    scheduleOpen = false
    backup.refresh()
    Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
  }
  onActionsChanged: if (actionIndex >= actions.length) actionIndex = Math.max(0, actions.length - 1)

  Service {
    id: backup
    settings: root.settings
    onScheduleSaved: root.scheduleOpen = false
  }

  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { backup.refresh(); return "ok" }
    function status(): string { return backup.installed ? root.backupState : "not-installed" }
  }

  TextMetrics {
    id: labelMetrics
    font.family: root.fontFamily
    font.pixelSize: Style.bar.iconFont
    text: root.barLabel
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: Model.icon(root.backupState, backup.installed)
    labelText: root.barLabel
    slotSize: root.barLabel === "" ? Style.bar.iconSlot : Style.bar.iconSlot + labelMetrics.advanceWidth + Style.space(4)
    active: root.alert
    dimmed: !backup.installed
    tooltipText: root.opened ? "" : Model.tooltip(backup.installed, root.backupState, backup.doc, backup.nowSec)
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) backup.refresh()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(560))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") backup.refresh()
      }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          PanelHero {
            id: hero
            width: parent.width
            title: Model.PRODUCT_NAME
            meta: backup.installed ? Model.headline(root.backupState, backup.doc, backup.nowSec) : "Not installed"
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconOpacity: backup.installed ? 1.0 : 0.5
            iconComponent: Component {
              Text {
                textFormat: Text.PlainText
                text: Model.icon(root.backupState, backup.installed)
                color: root.alert ? root.urgent : root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }
            }
          }

          // ---- not installed: a short hint instead of failing
          Column {
            visible: !backup.installed
            width: parent.width
            spacing: Style.space(8)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: "The " + Model.COMMAND + " command was not found. Install the Linux edition, then reopen this panel:"
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            TextEdit {
              width: parent.width
              readOnly: true
              selectByMouse: true
              textFormat: TextEdit.PlainText
              text: Model.INSTALL_HINT
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              wrapMode: TextEdit.WrapAnywhere
            }
          }

          Text {
            visible: backup.scheduleError !== "" || backup.lastError !== ""
            width: parent.width
            textFormat: Text.PlainText
            text: backup.scheduleError || backup.lastError
            color: root.urgent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          // ---- status
          Column {
            visible: backup.installed && backup.doc !== null
            width: parent.width
            spacing: Style.spacing.labelGap

            InfoPair { label: "State"; value: root.backupState }
            InfoPair {
              visible: Model.progressText(backup.doc) !== ""
              label: "Progress"; value: Model.progressText(backup.doc)
            }
            InfoPair {
              visible: Model.progressDetail(backup.doc) !== ""
              label: "Copied"; value: Model.progressDetail(backup.doc)
            }
            // Theme colours only: a faint track and a solid fill.
            Rectangle {
              visible: Model.progressFraction(backup.doc) >= 0
              width: parent.width
              height: Style.space(4)
              radius: height / 2
              color: Qt.alpha(root.foreground, 0.15)
              Rectangle {
                width: parent.width * Math.max(0, Model.progressFraction(backup.doc))
                height: parent.height
                radius: parent.radius
                color: root.foreground
              }
            }
            InfoPair { label: "Last run"; value: Model.lastRunText(backup.doc, backup.nowSec) }
            InfoPair { label: "Last success"; value: backup.doc ? Model.timeWithAgo(backup.doc.lastSuccessAt, backup.nowSec) : "–" }
            InfoPair { label: "Schedule"; value: Model.scheduleText(backup.doc) }
          }

          PanelSeparator {
            visible: backup.installed && backup.doc !== null
            foreground: root.foreground
          }

          Column {
            visible: backup.installed && backup.doc !== null
            width: parent.width
            spacing: Style.space(8)

            PanelSectionHeader {
              text: "Destinations"
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Text {
              visible: !backup.doc || backup.doc.destinations.length === 0
              width: parent.width
              textFormat: Text.PlainText
              text: "No backup recorded yet"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }

            Repeater {
              model: backup.doc ? backup.doc.destinations : []
              Column {
                required property var modelData
                width: parent.width
                spacing: Style.space(1)

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: Model.destinationTitle(modelData)
                  color: modelData.lastStatus === "failure" ? root.urgent : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: modelData.destination
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideMiddle
                }
                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: Model.destinationMeta(modelData, backup.nowSec)
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                }
              }
            }
          }

          PanelSeparator {
            visible: backup.installed
            foreground: root.foreground
          }

          // ---- actions
          Column {
            visible: backup.installed
            width: parent.width
            spacing: Style.space(6)

            Repeater {
              model: root.actions
              Button {
                required property var modelData
                required property int index
                width: parent.width
                text: modelData.label
                iconText: modelData.icon
                leftAlign: true
                foreground: root.foreground
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                bordered: true
                enabled: modelData.enabled
                opacity: enabled ? 1.0 : 0.5
                hasCursor: root.cursorActive && root.actionIndex === index
                onHovered: function(on) {
                  if (!on) return
                  root.cursorActive = true
                  root.actionIndex = index
                }
                onClicked: if (modelData.enabled) root.runAction(modelData.key)
              }
            }
          }
        }
      }
    }
  }

  component InfoPair: Row {
    property string label: ""
    property string value: ""

    width: parent.width
    spacing: Style.space(8)

    InfoLabel { text: label }
    Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[2].implicitWidth - parent.spacing * 2); height: 1 }
    InfoValue { text: value }
  }

  component InfoLabel: Text {
    textFormat: Text.PlainText
    color: root.foreground
    opacity: 0.6
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
  }

  component InfoValue: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: Style.font.bodySmall
    elide: Text.ElideRight
  }
}
