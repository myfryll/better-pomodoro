import QtQuick
import qs.Commons as Commons

Item {
  id: root
  property var backend: null
  property int tab: 0
  signal closeRequested()
  readonly property color line: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)
  readonly property color wash: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.09)
  readonly property string nickname: backend && backend.data && backend.data.nickname ? backend.data.nickname : "Profile"

  function tr(key) { return backend ? backend.t(key) : key }

  Rectangle { anchors.fill: parent; color: Commons.Color.background; border.width: 1; border.color: Commons.Color.accent }
  Rectangle {
    id: header
    x: 1; y: 1; width: parent.width - 2; height: 49
    color: root.wash; border.width: 1; border.color: root.line
    Row {
      x: 17; anchors.verticalCenter: parent.verticalCenter; spacing: 9
      Text { textFormat: Text.PlainText; text: "󰔟"; color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 21 }
      Text { textFormat: Text.PlainText; text: root.tr("app.title"); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 18 }
    }
    Text {
      anchors.right: parent.right; anchors.rightMargin: 19; anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: "×"; color: Commons.Color.foreground; font.pixelSize: 23
      MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.closeRequested() }
    }
  }
  Row {
    id: tabs
    x: 13; y: 58; width: parent.width - 26; height: 37; spacing: 7
    Repeater {
      model: [
        { label: root.tr("tab.home"), icon: "󰔟" },
        { label: root.tr("tab.activity"), icon: "󰃭" },
        { label: root.nickname, icon: "󰀄" }
      ]
      Rectangle {
        required property int index
        required property var modelData
        width: (tabs.width - 14) / 3; height: 37; radius: 3
        color: root.tab === index ? root.wash : "transparent"
        border.width: 1; border.color: root.tab === index ? Commons.Color.accent : root.line
        Behavior on color { ColorAnimation { duration: Commons.Style.duration(140) } }
        Behavior on border.color { ColorAnimation { duration: Commons.Style.duration(140) } }
        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          width: parent.width - 14
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          text: modelData.icon + "  " + modelData.label
          color: root.tab === index ? Commons.Color.accent : Commons.Color.foreground
          font.family: Commons.Style.fontFamily; font.pixelSize: 12
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = index }
      }
    }
  }
  AtlasMain {
    visible: root.tab === 0
    x: 1; y: 105; width: parent.width - 2; height: parent.height - y - 1
    backend: root.backend
  }
  AtlasActivity {
    visible: root.tab === 1
    x: 1; y: 105; width: parent.width - 2; height: parent.height - y - 1
    backend: root.backend
    onQuoteSelected: root.tab = 0
  }
  AtlasProfile {
    visible: root.tab === 2
    x: 1; y: 105; width: parent.width - 2; height: parent.height - y - 1
    backend: root.backend
  }
}
