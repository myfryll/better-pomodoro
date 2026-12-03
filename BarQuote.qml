import QtQuick
import qs.Commons as Commons

Item {
  id: root
  property string line: ""
  property string displayed: ""
  property color foreground: Commons.Color.foreground
  property string family: Commons.Style.fontFamily
  clip: true

  onLineChanged: {
    if (line === displayed) return
    if (!displayed) { displayed = line; return }
    switching.restart()
  }

  Text {
    id: label
    text: root.displayed
    textFormat: Text.PlainText
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    font.family: root.family
    font.pixelSize: Commons.Style.font.body
    color: root.foreground
    renderType: Text.NativeRendering
    elide: Text.ElideRight
  }

  SequentialAnimation {
    id: switching
    NumberAnimation { target: label; property: "opacity"; to: 0; duration: Commons.Style.duration(120); easing.type: Easing.OutCubic }
    ScriptAction { script: { root.displayed = root.line } }
    NumberAnimation { target: label; property: "opacity"; to: 1; duration: Commons.Style.duration(180); easing.type: Easing.OutCubic }
  }
}
