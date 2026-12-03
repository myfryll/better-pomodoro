import QtQuick
import QtQuick.Controls
import qs.Commons as Commons

Flickable {
  id: root
  property var backend: null
  readonly property var s: backend ? backend.data : ({})
  readonly property bool isBreak: s.phase === "short" || s.phase === "long"
  readonly property color muted: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.65)
  readonly property color line: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)
  readonly property color wash: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.09)
  readonly property var directions: (s.directions && s.directions.length) ? s.directions : ["Deep Work", "Coding", "Learning"]
  readonly property int hoveredDay: chartHover.day
  property bool barsRevealed: false

  clip: true
  contentWidth: width
  contentHeight: body.implicitHeight + 36
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

  function tr(key) { return backend ? backend.t(key) : key }
  function cmd(text) { if (backend) backend.command(text) }
  function focusSeconds(name) { return (s.atlasHours && s.atlasHours[name]) || 0 }
  function duration(seconds) { return backend ? backend.formatDuration(seconds) : "0 h 0 m" }
  function formatDate(iso) { return backend ? backend.formatDate(iso) : iso }
  function timerText() {
    if (s.in_overtime) return "+" + Math.floor((s.overtime || 0) / 60) + ":" + String(Math.floor((s.overtime || 0) % 60)).padStart(2, "0")
    return String(Math.floor((s.remaining || 0) / 60)).padStart(2, "0") + ":" + String(Math.floor((s.remaining || 0) % 60)).padStart(2, "0")
  }
  function langLabel() {
    var l = s.lang || "auto"
    if (l === "en") return tr("settings.langEn")
    if (l === "ru") return tr("settings.langRu")
    return tr("settings.langAuto")
  }

  Component.onCompleted: if (visible) barsRevealTimer.restart()
  onVisibleChanged: {
    if (visible) {
      contentY = 0
      barsRevealed = false
      barsRevealTimer.restart()
    } else {
      barsRevealed = false
    }
  }
  Timer { id: barsRevealTimer; interval: 24; onTriggered: root.barsRevealed = true }

  QtObject { id: chartHover; property int day: -1 }

  Column {
    id: body
    x: 18; y: 14; width: root.width - 36; spacing: 12

    Row {
      width: parent.width
      Text { width: parent.width / 2; textFormat: Text.PlainText; text: root.isBreak ? root.tr("phase.break") : s.in_overtime ? root.tr("phase.flow") : root.tr("phase.focus"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
      Text { width: parent.width / 2; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: root.tr("header.subtitle"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
    }
    Text { width: parent.width; height: 83; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: root.timerText(); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 72; font.weight: Font.Light }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
      Repeater {
        model: 4
        Rectangle { required property int index; width: 27; height: 5; radius: 2; color: index < ((s.cycles || 0) % 4) ? Commons.Color.accent : root.line }
      }
      Text { textFormat: Text.PlainText; text: "  " + root.tr("cycles.progress").arg((s.cycles || 0) % 4).arg(s.sessions || 0); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
      Text { textFormat: Text.PlainText; text: "↺"; color: Commons.Color.accent; font.pixelSize: 14; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd("reset_cycles") } }
    }
    Row {
      width: parent.width; spacing: 6
      Repeater {
        model: [{label:"25 / 5",f:25,b:5,l:15},{label:"45 / 10",f:45,b:10,l:30},{label:"50 / 10",f:50,b:10,l:30},{label:"60 / 15",f:60,b:15,l:45}]
        Rectangle {
          required property var modelData
          width: (body.width - 30) / 5; height: 29; radius: 3
          color: Math.round((s.focus_duration || 0) / 60) === modelData.f ? root.wash : "transparent"
          border.width: 1; border.color: Math.round((s.focus_duration || 0) / 60) === modelData.f ? Commons.Color.accent : root.line
          Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.label; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd("preset " + modelData.f + " " + modelData.b + " " + modelData.l) }
        }
      }
      Rectangle {
        width: (body.width - 30) / 5; height: 29; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
        Row { anchors.centerIn: parent; spacing: 11
          Text { textFormat: Text.PlainText; text: "−5"; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd("duration focus " + Math.max(5, Math.round((s.focus_duration || 1500) / 60) - 5)) } }
          Text { textFormat: Text.PlainText; text: "+5"; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11; MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd("duration focus " + Math.min(120, Math.round((s.focus_duration || 1500) / 60) + 5)) } }
        }
      }
    }
    Row {
      width: parent.width; spacing: 8
      Repeater {
        model: [
          { label: s.in_overtime ? root.tr("btn.toBreak") : s.running ? root.tr("btn.pause") : root.tr("btn.start"), cmd: s.in_overtime ? "break" : "toggle", primary: true },
          { label: root.tr("btn.reset"), cmd: "reset", primary: false },
          { label: root.tr("btn.skip"), cmd: "skip", primary: false }
        ]
        Rectangle {
          required property int index; required property var modelData
          width: index === 0 ? (body.width - 16) * 0.44 : (body.width - 16) * 0.28
          height: 42; radius: 3; color: modelData.primary ? Commons.Color.accent : "transparent"
          border.width: 1; border.color: modelData.primary ? Commons.Color.accent : root.line
          Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.label; color: modelData.primary ? Commons.Color.background : Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 13 }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd(modelData.cmd) }
        }
      }
    }
    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText; text: s.in_overtime ? root.tr("hint.flow") : s.running ? root.tr("hint.running") : root.tr("hint.paused"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }

    Rectangle {
      width: parent.width; height: 135; radius: 4; color: root.wash; border.width: 1; border.color: root.line
      Column {
        anchors.fill: parent; anchors.margins: 12; spacing: 8
        Text { textFormat: Text.PlainText; text: root.tr("goal.title"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12 }
        TextField {
          id: goalField; width: parent.width; height: 33
          placeholderText: root.tr("goal.placeholder")
          color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12; selectByMouse: true
          background: Rectangle { color: Commons.Color.background; border.width: 1; border.color: root.line; radius: 3 }
          Component.onCompleted: text = s.atlas_goal || ""
          onTextEdited: goalSave.restart()
          onEditingFinished: { goalSave.stop(); if (text.trim() !== (s.atlas_goal || "") && root.backend) root.backend.setAtlasGoal(text) }
          onAccepted: focus = false
        }
        Timer { id: goalSave; interval: 650; onTriggered: if (root.backend && goalField.text.trim() !== (s.atlas_goal || "")) root.backend.setAtlasGoal(goalField.text) }
        Connections { target: root.backend; function onDataChanged() { if (!goalField.activeFocus) goalField.text = s.atlas_goal || "" } }
        Row {
          width: parent.width; spacing: 8
          Text { width: parent.width * 0.59; textFormat: Text.PlainText; text: root.tr("goal.persisted"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
          Rectangle {
            width: parent.width * 0.41 - 8; height: 30; color: goalField.text.trim() ? Commons.Color.accent : root.line; radius: 3
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.tr("goal.done"); color: Commons.Color.background; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
            MouseArea { anchors.fill: parent; enabled: goalField.text.trim().length > 0; cursorShape: Qt.PointingHandCursor; onClicked: { var title = goalField.text.trim(); goalSave.stop(); goalField.focus = false; if (root.backend) { root.backend.setAtlasGoal(title); root.backend.completeAtlasGoal() } } }
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 6
      Text { textFormat: Text.PlainText; text: root.tr("direction.title"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
      ComboBox {
        id: directionPicker
        readonly property var owner: root
        width: parent.width; height: 39
        model: root.directions
        currentIndex: Math.max(0, root.directions.indexOf(s.atlas_direction || root.directions[0]))
        onActivated: index => { if (root.backend) root.backend.setAtlasDirection(root.directions[index]) }
        background: Rectangle { color: root.wash; border.width: 1; border.color: Commons.Color.accent; radius: 3 }
        contentItem: Text {
          textFormat: Text.PlainText
          leftPadding: 13; rightPadding: 35; verticalAlignment: Text.AlignVCenter
          text: directionPicker.currentText + "  ·  " + root.duration(root.focusSeconds(directionPicker.currentText))
          color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12; elide: Text.ElideRight
        }
        indicator: Text { x: directionPicker.width - width - 13; anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: "⌄"; color: Commons.Color.accent; font.pixelSize: 20 }
        delegate: ItemDelegate {
          required property int index
          required property string modelData
          width: directionPicker.width; height: 37
          highlighted: directionPicker.highlightedIndex === index
          onClicked: { directionPicker.currentIndex = index; directionPicker.popup.close(); if (directionPicker.owner.backend) directionPicker.owner.backend.setAtlasDirection(modelData) }
          background: Rectangle { color: highlighted ? directionPicker.owner.wash : Commons.Color.background; border.width: 0 }
          contentItem: Row {
            x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24
            Text { width: parent.width * 0.67; textFormat: Text.PlainText; elide: Text.ElideRight; text: modelData; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12 }
            Text { width: parent.width * 0.33; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: directionPicker.owner.duration(directionPicker.owner.focusSeconds(modelData)); color: directionPicker.owner.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
          }
        }
        popup: Popup {
          y: directionPicker.height + 3; width: directionPicker.width; padding: 2
          background: Rectangle { color: Commons.Color.background; border.width: 1; border.color: Commons.Color.accent; radius: 3 }
          contentItem: ListView { implicitHeight: contentHeight; model: directionPicker.popup.visible ? directionPicker.delegateModel : null; currentIndex: directionPicker.highlightedIndex; clip: true }
        }
        Connections { target: directionPicker.owner.backend; function onDataChanged() { if (!directionPicker.popup.visible) directionPicker.currentIndex = Math.max(0, directionPicker.owner.directions.indexOf(directionPicker.owner.s.atlas_direction || directionPicker.owner.directions[0])) } }
      }
    }

    QuoteCard {
      width: parent.width
      backend: root.backend
      isBreak: root.isBreak
      isFavorite: root.backend ? root.backend.isFavorite(root.backend.quoteIndex) : false
      breakPrompt: root.backend ? root.backend.breakPrompt : ""
      entry: root.backend ? root.backend.quote : ({ text: root.tr("quote.fallback"), author: "", source: "" })
      number: root.backend ? root.backend.quoteIndex + 1 : 1
      total: root.backend ? root.backend.quotes.length : 1
      onNextRequested: if (root.backend) { if (root.isBreak) root.backend.nextBreakPrompt(); else root.backend.nextQuote() }
      onFavoriteRequested: if (root.backend) root.backend.toggleFavorite()
    }

    Rectangle {
      width: parent.width; height: 70; radius: 4
      color: s.todayFrozen ? Qt.rgba(0.31, 0.76, 0.97, 0.11) : Qt.rgba(1.0, 0.42, 0.08, 0.09)
      border.width: 1; border.color: s.todayFrozen ? Qt.rgba(0.31, 0.76, 0.97, 0.45) : Qt.rgba(1.0, 0.45, 0.1, 0.32)
      Behavior on color { ColorAnimation { duration: Commons.Style.duration(180) } }
      Behavior on border.color { ColorAnimation { duration: Commons.Style.duration(180) } }
      Row { anchors.fill: parent; anchors.margins: 10; spacing: 11
        Text { textFormat: Text.PlainText; text: s.todayFrozen ? "❄" : "󰈸"; color: s.todayFrozen ? "#4fc3f7" : "#ff7420"; font.pixelSize: 28; anchors.verticalCenter: parent.verticalCenter }
        Column { width: parent.width - 170; spacing: 3; anchors.verticalCenter: parent.verticalCenter
          Text { textFormat: Text.PlainText; text: root.tr("streak.title").arg(s.streak || 0); color: s.todayFrozen ? "#4fc3f7" : "#ff7420"; font.family: Commons.Style.fontFamily; font.pixelSize: 13; font.weight: Font.Bold }
          Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: s.todayFrozen ? root.tr("streak.frozenHint") : ((s.streak || 0) ? root.tr("streak.activeHint").arg(s.longest || 0) : root.tr("streak.emptyHint")); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 10 }
        }
        Rectangle {
          id: freezeBtn
          readonly property bool active: !!s.todayFrozen
          readonly property bool canFreeze: active || (s.freezeTokens || 0) > 0
          width: 116; height: 34; radius: 4
          anchors.verticalCenter: parent.verticalCenter
          color: active ? Qt.rgba(0.31, 0.76, 0.97, 0.24) : (freezeArea.containsMouse && canFreeze ? Qt.rgba(0.31, 0.76, 0.97, 0.14) : "transparent")
          border.width: 1
          border.color: active ? "#4fc3f7" : (canFreeze ? Qt.rgba(0.31, 0.76, 0.97, 0.45) : root.line)
          opacity: canFreeze ? 1.0 : 0.45
          scale: freezeArea.pressed && canFreeze ? 0.96 : 1.0
          Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }
          Behavior on scale { NumberAnimation { duration: Commons.Style.duration(100); easing.type: Easing.OutCubic } }
          Column {
            anchors.centerIn: parent; spacing: 1
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: freezeBtn.active ? root.tr("streak.frozenBtn") : root.tr("streak.freezeBtn")
              color: freezeBtn.canFreeze ? "#4fc3f7" : root.muted
              font.family: Commons.Style.fontFamily; font.pixelSize: 10; font.weight: Font.DemiBold
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: freezeBtn.active ? root.tr("streak.unfreezeHint") : root.tr("streak.shields").arg(s.freezeTokens || 0)
              color: root.muted
              font.family: Commons.Style.fontFamily; font.pixelSize: 9
            }
          }
          MouseArea {
            id: freezeArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: freezeBtn.canFreeze
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.backend) root.backend.toggleFreeze()
          }
        }
      }
    }

    Text { textFormat: Text.PlainText; text: root.tr("progress.title"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12 }

    Rectangle {
      id: dailyGoalBox
      readonly property real goalSec: Math.max(900, s.dailyGoal || 7200)
      readonly property real todaySec: s.today || 0
      readonly property real ratio: Math.min(1.0, todaySec / goalSec)
      readonly property int pct: Math.round((todaySec / goalSec) * 100)
      readonly property bool reached: todaySec >= goalSec
      width: parent.width; height: 66; radius: 4
      color: reached ? Qt.rgba(0.24, 0.77, 0.45, 0.10) : root.wash
      border.width: 1; border.color: reached ? Qt.rgba(0.24, 0.77, 0.45, 0.42) : root.line
      Behavior on color { ColorAnimation { duration: Commons.Style.duration(180) } }
      Behavior on border.color { ColorAnimation { duration: Commons.Style.duration(180) } }

      Column {
        anchors.fill: parent; anchors.margins: 10; spacing: 8
        Row {
          width: parent.width; spacing: 6
          Text {
            width: parent.width - 118
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: (dailyGoalBox.reached ? root.tr("dailyGoal.reached") : root.tr("dailyGoal.active")).arg(root.duration(dailyGoalBox.todaySec)).arg(root.duration(dailyGoalBox.goalSec))
            color: dailyGoalBox.reached ? "#3dc474" : Commons.Color.foreground
            font.family: Commons.Style.fontFamily; font.pixelSize: 11; font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            width: 38; horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            text: dailyGoalBox.pct + "%"
            color: dailyGoalBox.reached ? "#3dc474" : Commons.Color.accent
            font.family: Commons.Style.fontFamily; font.pixelSize: 11; font.weight: Font.DemiBold
            anchors.verticalCenter: parent.verticalCenter
          }
          Rectangle {
            width: 32; height: 20; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "−30"; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.setDailyGoal(Math.max(30, Math.round(dailyGoalBox.goalSec / 60) - 30)) }
          }
          Rectangle {
            width: 32; height: 20; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "+30"; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 9 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.setDailyGoal(Math.min(720, Math.round(dailyGoalBox.goalSec / 60) + 30)) }
          }
        }
        Rectangle {
          width: parent.width; height: 8; radius: 4; color: root.line
          Rectangle {
            height: parent.height; radius: 4
            width: parent.width * dailyGoalBox.ratio
            color: dailyGoalBox.reached ? "#3dc474" : Commons.Color.accent
            Behavior on width { NumberAnimation { duration: Commons.Style.duration(240); easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: Commons.Style.duration(180) } }
          }
        }
      }
    }

    Grid {
      width: parent.width; columns: 2; columnSpacing: 8; rowSpacing: 8
      Repeater {
        model: [
          { label: root.tr("stat.today"), value: s.today, sub: "" },
          { label: root.tr("stat.week"), value: s.week, sub: "" },
          { label: root.tr("stat.month"), value: s.month, sub: "" },
          { label: root.tr("stat.all"), value: s.all, sub: s.firstDay ? root.tr("stat.since").arg(root.formatDate(s.firstDay)) : "" },
          { label: root.tr("stat.dailyAvg").arg(s.activeDays || 0), value: s.dailyAvg, sub: "" },
          { label: root.tr("stat.recentAvg"), value: s.recentAvg, sub: "" }
        ]
        Rectangle {
          required property var modelData
          width: (body.width - 8) / 2; height: 59; radius: 3; color: root.wash
          Column { x: 11; width: parent.width - 22; anchors.verticalCenter: parent.verticalCenter; spacing: 3
            Row {
              width: parent.width; spacing: 6
              Text { id: statLabel; textFormat: Text.PlainText; text: modelData.label; color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
              Text {
                visible: !!modelData.sub
                textFormat: Text.PlainText
                text: modelData.sub || ""
                color: root.muted; opacity: 0.72
                font.family: Commons.Style.fontFamily; font.pixelSize: 9
                anchors.baseline: statLabel.baseline
              }
            }
            Text { textFormat: Text.PlainText; text: root.duration(modelData.value); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 18 }
          }
        }
      }
    }

    Text { textFormat: Text.PlainText; text: root.tr("stat.bestDay").arg(root.duration(s.best)) + (s.bestDay ? "  (" + root.formatDate(s.bestDay) + ")" : ""); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
    Text { textFormat: Text.PlainText; visible: (s.calendarDays || 0) > 0; text: root.tr("stat.fromFirst").arg(root.duration(s.calendarAvg)).arg(s.calendarDays || 0); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }

    Text {
      textFormat: Text.PlainText
      text: root.hoveredDay >= 0 && (s.recent || [])[root.hoveredDay]
            ? (root.formatDate(s.recent[root.hoveredDay].day) + " · " + root.duration(s.recent[root.hoveredDay].seconds))
            : root.tr("chart.hoverPrompt")
      color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11
    }

    Row {
      width: parent.width; height: 66; spacing: 7
      Repeater {
        model: 7
        Item {
          required property int index
          readonly property var dayData: (s.recent || [])[index] || ({ day: "", weekday: index, seconds: 0 })
          readonly property bool isHovered: root.hoveredDay === index
          readonly property real targetHeight: Math.max(3, Math.min(40, dayData.seconds / Math.max(3000, ...(s.recent || []).map(d => d.seconds)) * 40))
          width: (body.width - 42) / 7; height: 66
          Rectangle {
            x: 5; width: parent.width - 10; radius: 3
            height: root.barsRevealed ? parent.targetHeight : 3
            y: 41 - height
            color: Commons.Color.accent
            opacity: parent.isHovered ? 1.0 : (index === 6 ? 0.92 : 0.48)
            scale: parent.isHovered ? 1.06 : 1.0
            transformOrigin: Item.Bottom
            Behavior on height { NumberAnimation { duration: Commons.Style.duration(160 + index * 20); easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Commons.Style.duration(120); easing.type: Easing.OutCubic } }
          }
          Text {
            y: 45; width: parent.width; horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: root.tr("weekday." + (dayData.weekday !== undefined ? dayData.weekday : index))
            color: parent.isHovered ? Commons.Color.accent : root.muted
            font.family: Commons.Style.fontFamily; font.pixelSize: 10
            font.weight: parent.isHovered || index === 6 ? Font.DemiBold : Font.Normal
            Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }
          }
          MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: chartHover.day = index; onExited: if (chartHover.day === index) chartHover.day = -1 }
        }
      }
    }

    Row {
      width: parent.width; spacing: 6
      Repeater {
        model: [
          { label: s.sound ? root.tr("settings.soundOn") : root.tr("settings.soundOff"), cmd: "sound" },
          { label: s.notify ? root.tr("settings.notifyOn") : root.tr("settings.notifyOff"), cmd: "notify" },
          { label: s.overtime_mode ? root.tr("settings.flowOn") : root.tr("settings.flowOff"), cmd: "overtime_mode" }
        ]
        Rectangle {
          required property var modelData
          width: (body.width - 12) / 3; height: 29; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
          Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.label; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cmd(modelData.cmd) }
        }
      }
    }

    Row {
      width: parent.width; spacing: 6
      Rectangle {
        width: (body.width - 6) / 2; height: 29; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: s.showBarQuote !== false ? root.tr("settings.barQuoteOn") : root.tr("settings.barQuoteOff"); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.toggleBarQuote() }
      }
      Rectangle {
        width: (body.width - 6) / 2; height: 29; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
        Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.langLabel(); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.cycleLang() }
      }
    }
  }
}
