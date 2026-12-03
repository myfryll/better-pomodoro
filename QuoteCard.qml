import QtQuick
import Quickshell
import qs.Commons as Commons

Rectangle {
  id: root
  property var backend: null
  property var entry: ({ text: "", author: "", note: "", work: "", reference: "", source: "" })
  property int number: 1
  property int total: 120
  property bool isBreak: false
  property bool isFavorite: false
  property string breakPrompt: ""
  property var shown: ({ text: "", author: "", note: "", work: "", reference: "", source: "" })
  signal nextRequested()
  signal favoriteRequested()

  function tr(key) { return backend ? backend.t(key) : key }

  width: 412; height: 184
  color: isBreak ? Qt.rgba(0.2, 0.75, 0.45, 0.08) : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.07)
  border.width: 1
  border.color: isBreak ? Qt.rgba(0.25, 0.8, 0.45, 0.28) : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.18)
  radius: 4

  onEntryChanged: {
    if (isBreak) return
    if (!entry || !entry.text || entry.text === shown.text) return
    if (!shown.text) { shown = entry; return }
    change.restart()
  }

  SequentialAnimation {
    id: change
    NumberAnimation { target: content; property: "opacity"; to: 0; duration: Commons.Style.duration(120); easing.type: Easing.OutCubic }
    ScriptAction { script: { root.shown = root.entry; content.y = 36 } }
    ParallelAnimation {
      NumberAnimation { target: content; property: "opacity"; to: 1; duration: Commons.Style.duration(200); easing.type: Easing.OutCubic }
      NumberAnimation { target: content; property: "y"; to: 30; duration: Commons.Style.duration(200); easing.type: Easing.OutCubic }
    }
  }

  Text {
    x: 16; y: 10
    textFormat: Text.PlainText
    text: root.isBreak ? root.tr("quote.headerBreak") : root.tr("quote.headerFocus")
    font.family: Commons.Style.fontFamily
    font.pixelSize: 11
    color: root.isBreak ? "#3dc474" : Commons.Color.accent
  }

  Text {
    anchors.right: parent.right; anchors.rightMargin: 16; y: 10
    textFormat: Text.PlainText
    text: root.isBreak ? root.tr("quote.microPause") : (root.number + " / " + root.total)
    font.family: Commons.Style.fontFamily
    font.pixelSize: 11
    color: Commons.Color.foreground
    opacity: 0.7
  }

  Item {
    id: content
    x: 16; y: 30; width: parent.width - 32; height: 125

    Text {
      y: 3; width: parent.width; height: 75
      textFormat: Text.PlainText
      text: root.isBreak ? (root.breakPrompt || root.tr("quote.defaultBreak")) : (root.shown.text || "")
      wrapMode: Text.WordWrap
      font.family: Commons.Style.fontFamily
      font.pixelSize: root.isBreak ? 17 : 16
      lineHeight: 1.18
      color: Commons.Color.foreground
    }

    Text {
      y: 83; width: parent.width - 34
      textFormat: Text.PlainText
      text: root.isBreak ? root.tr("quote.bodyAdvice") : (root.shown.author || "")
      elide: Text.ElideRight
      font.family: Commons.Style.fontFamily
      font.pixelSize: 14
      font.weight: Font.Medium
      color: root.isBreak ? "#3dc474" : Commons.Color.accent
    }

    Text {
      y: 107; width: parent.width - 34
      textFormat: Text.PlainText
      text: root.isBreak ? root.tr("quote.pauseHint") : [root.shown.work, root.shown.reference].filter(v => v).join(" · ")
      elide: Text.ElideRight
      font.family: Commons.Style.fontFamily
      font.pixelSize: 11
      color: Commons.Color.foreground
      opacity: 0.72
    }
  }

  Text {
    x: 16; y: 163
    textFormat: Text.PlainText
    text: root.isBreak ? root.tr("quote.clickTip") : (root.shown.note || "")
    font.family: Commons.Style.fontFamily
    font.pixelSize: 10
    color: Commons.Color.foreground
    opacity: 0.6
  }

  Text {
    anchors.right: parent.right; anchors.rightMargin: 16; y: 163
    textFormat: Text.PlainText
    text: root.isBreak ? root.tr("quote.tipNext") : root.tr("quote.autoNext")
    font.family: Commons.Style.fontFamily
    font.pixelSize: 10
    color: root.isBreak ? "#3dc474" : Commons.Color.accent
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.nextRequested()
  }

  Rectangle {
    id: favButton
    x: parent.width - 36; y: 100; width: 26; height: 26; radius: 4
    color: favArea.containsMouse ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.14) : "transparent"
    visible: !root.isBreak
    scale: favArea.pressed ? 0.94 : (favArea.containsMouse ? 1.06 : 1.0)
    Behavior on scale { NumberAnimation { duration: Commons.Style.duration(120); easing.type: Easing.OutCubic } }
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.isFavorite ? "★" : "☆"
      font.pixelSize: 17
      color: root.isFavorite ? "#f5b82e" : Commons.Color.foreground
      opacity: root.isFavorite ? 1.0 : 0.6
      Behavior on color { ColorAnimation { duration: Commons.Style.duration(150) } }
    }
    MouseArea {
      id: favArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.favoriteRequested()
    }
  }

  Rectangle {
    x: parent.width - 32; y: 129; width: 22; height: 24; color: "transparent"
    visible: !root.isBreak && !!root.shown.source
    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "↗"; font.pixelSize: 17; color: Commons.Color.accent }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally(root.shown.source) }
  }
}
