import QtQuick
import QtQuick.Controls
import qs.Commons as Commons

Flickable {
  id: root
  property var backend: null
  readonly property var s: backend ? backend.data : ({})
  readonly property color muted: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.65)
  readonly property color line: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)
  readonly property color wash: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.09)
  readonly property var heatmapData: s.heatmap || []
  readonly property var heatmapMonths: s.heatmapMonths || []
  readonly property var achievements: s.achievements || []
  readonly property var favoriteQuotes: backend ? backend.favoriteQuotes : []
  readonly property int unlockedCount: {
    var n = 0
    for (var i = 0; i < achievements.length; i++) {
      if (achievements[i] && achievements[i].unlocked) n++
    }
    return n
  }
  property int hoveredCell: -1
  property bool shown: false
  signal quoteSelected()

  clip: true
  contentWidth: width
  contentHeight: body.implicitHeight + 36
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

  onVisibleChanged: {
    if (visible) {
      contentY = 0
      hoveredCell = -1
      shown = false
      enterTimer.restart()
    } else {
      shown = false
    }
  }
  Component.onCompleted: if (visible) enterTimer.restart()

  Timer { id: enterTimer; interval: 16; onTriggered: root.shown = true }

  function tr(key) { return backend ? backend.t(key) : key }
  function formatDuration(seconds) { return backend ? backend.formatDuration(seconds) : "0 h 0 m" }
  function formatDate(iso) { return backend ? backend.formatDate(iso) : iso }
  function levelColor(level, future, frozen) {
    if (future) return "transparent"
    if (frozen && level <= 0) return Qt.rgba(0.31, 0.76, 0.97, 0.42)
    if (level <= 0) return Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.07)
    if (level === 1) return Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.28)
    if (level === 2) return Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.52)
    if (level === 3) return Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.76)
    return Commons.Color.accent
  }

  Column {
    id: body
    x: 18; y: 14; width: root.width - 36; spacing: 14
    opacity: root.shown ? 1 : 0
    scale: root.shown ? 1 : 0.97
    transformOrigin: Item.Top
    Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Commons.Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Commons.Style.easeOut } }

    Row {
      width: parent.width
      Text {
        width: parent.width * 0.56
        textFormat: Text.PlainText
        text: root.tr("activity.heatmapTitle")
        color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
      }
      Text {
        width: parent.width * 0.44
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
        text: root.tr("activity.activeDays").arg(s.activeDays || 0) + (s.firstDay ? (" · " + root.tr("stat.since").arg(root.formatDate(s.firstDay))) : "")
        color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 10
      }
    }

    Rectangle {
      width: parent.width
      height: hmColumn.implicitHeight + 24
      radius: 5
      color: root.wash
      border.width: 1; border.color: root.line

      Column {
        id: hmColumn
        x: 12; y: 12; width: parent.width - 24; spacing: 8

        Row {
          x: 28; spacing: 4
          Repeater {
            model: 16
            Text {
              required property int index
              readonly property int monthNum: root.heatmapMonths[index] || 0
              width: 25
              textFormat: Text.PlainText
              text: monthNum > 0 ? root.tr("month." + monthNum) : ""
              color: root.muted
              font.family: Commons.Style.fontFamily
              font.pixelSize: 9
            }
          }
        }

        Row {
          spacing: 6

          Column {
            width: 22; spacing: 4
            Repeater {
              model: [0, -1, 2, -1, 4, -1, 6]
              Text {
                required property int modelData
                width: 22; height: 25
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                text: modelData >= 0 ? root.tr("weekday." + modelData) : ""
                color: root.muted
                font.family: Commons.Style.fontFamily
                font.pixelSize: 9
              }
            }
          }

          Grid {
            rows: 7
            columns: 16
            flow: Grid.TopToBottom
            rowSpacing: 4
            columnSpacing: 4

            Repeater {
              model: root.heatmapData.length
              Rectangle {
                id: cellRect
                required property int index
                readonly property var cell: root.heatmapData[index] || ({ day: "", seconds: 0, sessions: 0, level: 0, frozen: false, future: false, today: false, col: 0, row: 0 })
                readonly property bool isHovered: root.hoveredCell === index
                width: 25; height: 25; radius: 4
                color: root.levelColor(cell.level, cell.future, cell.frozen)
                border.width: cell.today ? 1.5 : (cell.frozen ? 1 : (isHovered && !cell.future ? 1.5 : (cell.future ? 1 : 0)))
                border.color: cell.today ? Commons.Color.foreground : (cell.frozen ? "#4fc3f7" : (isHovered ? Commons.Color.foreground : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.08)))
                opacity: root.shown ? (cell.future ? 0.3 : 1.0) : 0.0
                scale: isHovered && !cell.future ? 1.12 : 1.0
                z: isHovered ? 2 : 0

                Behavior on color { ColorAnimation { duration: Commons.Style.duration(180) } }
                Behavior on scale { NumberAnimation { duration: Commons.Style.duration(120); easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Commons.Style.duration(Math.min(280, 120 + (cell.col || 0) * 10)); easing.type: Easing.OutCubic } }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  enabled: !cellRect.cell.future
                  onEntered: root.hoveredCell = cellRect.index
                  onExited: if (root.hoveredCell === cellRect.index) root.hoveredCell = -1
                }
              }
            }
          }
        }

        Row {
          width: parent.width
          Text {
            width: parent.width - 148
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: {
              if (root.hoveredCell >= 0 && root.heatmapData[root.hoveredCell]) {
                var c = root.heatmapData[root.hoveredCell]
                var d = root.formatDate(c.day)
                if (c.seconds > 0) return root.tr("activity.daySummary").arg(d).arg(root.formatDuration(c.seconds)).arg(c.sessions) + (c.frozen ? root.tr("activity.shieldTag") : "")
                if (c.frozen) return root.tr("activity.frozenDay").arg(d)
                return root.tr("activity.noFocus").arg(d)
              }
              return root.tr("activity.hoverPrompt")
            }
            color: root.hoveredCell >= 0 ? Commons.Color.foreground : root.muted
            font.family: Commons.Style.fontFamily
            font.pixelSize: 10
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            spacing: 4
            anchors.verticalCenter: parent.verticalCenter
            Text { textFormat: Text.PlainText; text: root.tr("activity.less"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 9; anchors.verticalCenter: parent.verticalCenter }
            Repeater {
              model: [0, 1, 2, 3, 4]
              Rectangle {
                required property int modelData
                width: 11; height: 11; radius: 2
                color: root.levelColor(modelData, false, false)
                anchors.verticalCenter: parent.verticalCenter
              }
            }
            Text { textFormat: Text.PlainText; text: root.tr("activity.more"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 9; anchors.verticalCenter: parent.verticalCenter }
          }
        }
      }
    }

    Row {
      width: parent.width
      Text {
        width: parent.width * 0.62
        textFormat: Text.PlainText
        text: root.tr("activity.achievementsTitle")
        color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold
      }
      Text {
        width: parent.width * 0.38
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
        text: root.tr("activity.unlockedCount").arg(root.unlockedCount).arg(root.achievements.length)
        color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11
      }
    }

    Grid {
      width: parent.width
      columns: 2
      columnSpacing: 8
      rowSpacing: 8

      Repeater {
        model: root.achievements
        Rectangle {
          required property var modelData
          readonly property bool done: !!modelData.unlocked
          readonly property real frac: modelData.target > 0 ? Math.max(0, Math.min(1, (modelData.progress || 0) / modelData.target)) : 0
          width: (body.width - 8) / 2
          height: 82
          radius: 4
          color: done ? root.wash : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.03)
          border.width: 1
          border.color: done ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.45) : root.line

          Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Row {
              width: parent.width; spacing: 6
              Text { textFormat: Text.PlainText; text: modelData.icon || "🏆"; font.pixelSize: 15; opacity: done ? 1.0 : 0.45 }
              Text {
                width: parent.width - 42
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.tr("ach." + modelData.id + ".title")
                color: done ? Commons.Color.foreground : root.muted
                font.family: Commons.Style.fontFamily; font.pixelSize: 12; font.weight: done ? Font.DemiBold : Font.Normal
                anchors.verticalCenter: parent.verticalCenter
              }
              Text { textFormat: Text.PlainText; text: done ? "✓" : ""; color: "#3dc474"; font.family: Commons.Style.fontFamily; font.pixelSize: 13; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
            }

            Text {
              width: parent.width
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: root.tr("ach." + modelData.id + ".desc")
              color: root.muted
              font.family: Commons.Style.fontFamily; font.pixelSize: 10
            }

            Item {
              width: parent.width; height: 14
              Rectangle {
                y: 7; width: parent.width - 78; height: 4; radius: 2
                color: root.line
                Rectangle {
                  height: parent.height; radius: 2
                  width: parent.width * frac
                  color: done ? "#3dc474" : Commons.Color.accent
                  Behavior on width { NumberAnimation { duration: Commons.Style.duration(240); easing.type: Easing.OutCubic } }
                }
              }
              Text {
                anchors.right: parent.right
                y: 1
                width: 74
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.backend ? root.backend.achievementDetail(modelData) : ""
                color: done ? "#3dc474" : root.muted
                font.family: Commons.Style.fontFamily; font.pixelSize: 9
              }
            }
          }
        }
      }
    }

    Row {
      width: parent.width
      Text { width: parent.width * 0.7; textFormat: Text.PlainText; text: root.tr("activity.favoritesTitle"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
      Text { width: parent.width * 0.3; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: root.tr("activity.favoritesCount").arg(root.favoriteQuotes.length); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
    }

    Rectangle {
      visible: root.favoriteQuotes.length === 0
      width: parent.width; height: 54; radius: 4
      color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.03)
      border.width: 1; border.color: root.line
      Text {
        anchors.centerIn: parent
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: root.tr("activity.favoritesEmpty")
        color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11
      }
    }

    Column {
      width: parent.width; spacing: 8
      visible: root.favoriteQuotes.length > 0
      Repeater {
        model: root.favoriteQuotes
        Rectangle {
          required property int modelData
          readonly property var quoteEntry: (root.backend && root.backend.quotes && root.backend.quotes[modelData])
            ? root.backend.quotes[modelData]
            : ({ text: "", author: "", note: "" })
          width: parent.width
          height: favCol.implicitHeight + 18
          radius: 4
          color: favCardArea.containsMouse ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.14) : root.wash
          border.width: 1; border.color: root.line
          Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }

          MouseArea {
            id: favCardArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (root.backend) root.backend.setQuote(modelData)
              root.quoteSelected()
            }
          }

          Column {
            id: favCol
            x: 12; y: 9; width: parent.width - 48; spacing: 3
            Text { width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText; text: quoteEntry.text || ""; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12 }
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: quoteEntry.author + (quoteEntry.note ? "  ·  " + quoteEntry.note : ""); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 10 }
          }

          Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 26; height: 26; radius: 4
            color: rmArea.containsMouse ? Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.10) : "transparent"
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "★"; color: "#f5b82e"; font.pixelSize: 15 }
            MouseArea { id: rmArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.toggleFavorite(modelData) }
          }
        }
      }
    }
  }
}
