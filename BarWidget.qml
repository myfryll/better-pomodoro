import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "myfryll.better-pomodoro"
  readonly property var backend: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
  readonly property bool ready: backend && backend.connected
  readonly property var widgetScreen: root.QsWindow.window ? root.QsWindow.window.screen : null
  readonly property real quoteWidth: Math.max(100, Math.min(300, ((widgetScreen ? widgetScreen.width : 1920) - 1100) * 0.36))
  property bool popupOpen: false
  readonly property bool opened: popupOpen

  readonly property bool isOvertime: ready && backend.data.in_overtime
  readonly property bool isBreak: ready && (backend.data.phase === "short" || backend.data.phase === "long")
  readonly property int streakDays: ready ? (backend.data.streak || 0) : 0
  readonly property string taskName: ready ? (backend.data.atlas_goal || "") : ""
  readonly property bool showBarQuote: !ready || backend.data.showBarQuote !== false
  readonly property real progressFraction: {
    if (!ready) return 0
    if (isOvertime) return 1.0
    var tot = backend.data.total || (backend.data.phase === "focus" ? (backend.data.focus_duration || 3000) : backend.data.phase === "long" ? (backend.data.long_duration || 1800) : (backend.data.short_duration || 600))
    var rem = backend.data.remaining || 0
    return Math.max(0, Math.min(1, (tot - rem) / tot))
  }

  function tr(key) { return backend ? backend.t(key) : key }
  function open() { popupOpen = true }
  function close() { popupOpen = false }
  function closeForPopoutSwitch() { close() }
  function togglePanel() { popupOpen = !popupOpen }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vertical ? (root.isOvertime ? "+" : (root.isBreak ? "☕" : "󰔟")) : (root.ready ? root.backend.timerText() : "50:00")
    labelVisible: root.vertical
    fixedWidth: root.vertical ? -1 : strip.implicitWidth + button.scaledHorizontalMargin * 2
    tooltipText: {
      if (!root.ready) return "Better Pomodoro"
      var parts = []
      if (root.isOvertime) parts.push(root.tr("tooltip.flow").arg(root.backend.timerText()))
      else if (root.isBreak) parts.push(root.tr("tooltip.break").arg(root.backend.timerText()))
      else parts.push(root.tr("tooltip.focus").arg(root.backend.timerText()))
      if (root.streakDays > 0) parts.push(root.tr("tooltip.streak").arg(root.streakDays))
      if (root.taskName !== "") parts.push(root.tr("tooltip.goal").arg(root.taskName))
      else if (root.isBreak) parts.push("💡 " + root.backend.breakPrompt)
      else parts.push(root.backend.quote.text + " — " + root.backend.quote.author)
      return parts.join("\n")
    }

    Rectangle {
      anchors.fill: parent
      radius: 4
      color: "transparent"
      clip: true

      Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width * root.progressFraction
        color: root.isOvertime ? Qt.rgba(1.0, 0.4, 0.15, 0.14)
             : root.isBreak ? Qt.rgba(0.25, 0.8, 0.45, 0.10)
             : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.11)
        visible: root.ready && root.backend.data.running
        Behavior on width { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }
      }

      Rectangle {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        height: 2
        width: parent.width * root.progressFraction
        color: root.isOvertime ? "#ff6030" : (root.isBreak ? "#3dc474" : Commons.Color.accent)
        visible: root.ready && root.backend.data.running
        Behavior on width { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }
      }
    }

    Row {
      id: strip
      visible: !root.vertical
      anchors.centerIn: parent
      spacing: 8

      Canvas {
        id: progressRing
        width: 14; height: 14
        anchors.verticalCenter: parent.verticalCenter
        antialiasing: true
        property real progress: root.progressFraction
        property color ringColor: root.isOvertime ? "#ff6030" : (root.isBreak ? "#3dc474" : Commons.Color.accent)
        property color trackColor: Qt.rgba(button.foreground.r, button.foreground.g, button.foreground.b, 0.18)

        onProgressChanged: requestPaint()
        onRingColorChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var cx = width / 2
          var cy = height / 2
          var radius = width / 2 - 1.2

          ctx.beginPath()
          ctx.arc(cx, cy, radius, 0, 2 * Math.PI)
          ctx.lineWidth = 1.8
          ctx.strokeStyle = trackColor
          ctx.stroke()

          if (progress > 0) {
            ctx.beginPath()
            var start = -Math.PI / 2
            var end = start + (2 * Math.PI * Math.min(1.0, Math.max(0.03, progress)))
            ctx.arc(cx, cy, radius, start, end)
            ctx.lineWidth = 2.0
            ctx.strokeStyle = ringColor
            ctx.lineCap = "round"
            ctx.stroke()
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        text: (root.isOvertime ? "󰔛 " : (root.isBreak ? "☕ " : "󰔟 ")) + (root.ready ? root.backend.timerText() : "50:00")
        anchors.verticalCenter: parent.verticalCenter
        color: root.isOvertime ? "#ff6830"
             : (root.ready && root.backend.data.running ? (root.isBreak ? "#3dc474" : Commons.Color.accent) : button.foreground)
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
        font.weight: root.isOvertime ? Font.DemiBold : Font.Normal
      }

      Row {
        visible: root.streakDays > 0
        spacing: 3
        anchors.verticalCenter: parent.verticalCenter

        Text {
          textFormat: Text.PlainText
          text: root.ready && root.backend.data.todayFrozen ? "❄" : "󰈸"
          color: root.ready && root.backend.data.todayFrozen ? "#4fc3f7" : "#ff7020"
          font.family: button.fontFamily
          font.pixelSize: button.fontSize + 1
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          textFormat: Text.PlainText
          text: String(root.streakDays)
          color: root.ready && root.backend.data.todayFrozen ? "#4fc3f7" : "#ff8c38"
          font.family: button.fontFamily
          font.pixelSize: button.fontSize - 1
          font.weight: Font.DemiBold
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Text {
        visible: root.showBarQuote
        textFormat: Text.PlainText
        text: "·"
        color: button.foreground
        opacity: 0.45
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: button.fontSize
      }

      BarQuote {
        visible: root.showBarQuote
        width: root.quoteWidth
        height: root.barSize
        line: {
          if (!root.ready) return "One step now."
          if (root.isBreak) return "☕ " + root.backend.breakPrompt
          if (root.taskName !== "") return root.tr("bar.goalPrefix").arg(root.taskName)
          return root.backend.quote.text + " — " + root.backend.quote.author
        }
        foreground: root.taskName !== "" ? Commons.Color.accent : button.foreground
        family: button.fontFamily
        opacity: 0.85
      }
    }

    active: root.ready && root.backend.data.running
    onPressed: b => {
      if (b === Qt.RightButton && root.ready) root.backend.command("toggle")
      else root.togglePanel()
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    padding: 0
    contentWidth: popup.fittedContentWidth(560)
    contentHeight: popup.cappedContentHeight(atlasPanel.tab === 2 ? 720 : 890)

    AtlasPanel {
      id: atlasPanel
      width: popup.contentWidth
      height: popup.contentHeight
      backend: root.backend
      onCloseRequested: root.close()
    }
  }

  IpcHandler {
    target: "better-pomodoro-panel"
    function open(): void { root.open() }
    function home(): void { atlasPanel.tab = 0; root.open() }
    function activity(): void { atlasPanel.tab = 1; root.open() }
    function profile(): void { atlasPanel.tab = 2; root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.togglePanel() }
  }
}
