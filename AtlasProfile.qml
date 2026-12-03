import QtQuick
import QtQuick.Controls
import qs.Commons as Commons

Flickable {
  id: root
  property var backend: null
  readonly property var s: backend ? backend.data : ({})
  readonly property var directions: (s.directions && s.directions.length) ? s.directions : ["Deep Work", "Coding", "Learning"]
  readonly property string nickname: s.nickname || "Focus"
  readonly property string avatarValue: s.avatar || "monogram"
  readonly property bool isImageAvatar: avatarValue !== "monogram" && !avatarValue.startsWith("icon:")
  readonly property string avatarIcon: avatarValue.startsWith("icon:") ? avatarValue.slice(5) : ""
  readonly property color line: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.18)
  readonly property color muted: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.68)
  readonly property color panel: Qt.rgba(Commons.Color.accent.r * 0.08 + Commons.Color.background.r * 0.92, Commons.Color.accent.g * 0.08 + Commons.Color.background.g * 0.92, Commons.Color.accent.b * 0.08 + Commons.Color.background.b * 0.92, 1)
  readonly property int level: 1 + Math.floor((s.all || 0) / 18000)
  readonly property int levelSeconds: (s.all || 0) % 18000
  property bool editMode: false

  clip: true
  contentWidth: width
  contentHeight: body.implicitHeight + 28
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

  function tr(key) { return backend ? backend.t(key) : key }
  function seconds(name) { return (s.atlasHours && s.atlasHours[name]) || 0 }
  function time(value) { return backend ? backend.formatDuration(value) : "0 h 0 m" }
  function formatDate(iso) { return backend ? backend.formatDate(iso) : iso }

  Column {
    id: body
    x: 15; y: 15; width: root.width - 30; spacing: 14

    Rectangle {
      id: hero
      width: parent.width
      height: Math.max(360, rightCol.implicitHeight + 44)
      radius: 5
      color: root.panel; border.width: 1; border.color: root.line

      // Left side: Neutral customizable avatar card
      Item {
        id: avatarPane
        x: 16; y: 24; width: hero.width * 0.40; height: hero.height - 48

        Rectangle {
          anchors.centerIn: parent
          width: Math.min(parent.width, 176)
          height: width
          radius: width / 2
          border.width: 2
          border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.55)
          gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.24) }
            GradientStop { position: 1.0; color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.85) }
          }
          clip: true

          Image {
            id: customAvatarImg
            anchors.fill: parent
            visible: root.isImageAvatar && status === Image.Ready
            source: root.isImageAvatar ? (root.avatarValue.startsWith("file://") ? root.avatarValue : ("file://" + root.avatarValue)) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
          }

          // Fallback neutral monogram or icon
          Text {
            visible: !customAvatarImg.visible
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: root.avatarIcon !== "" ? root.avatarIcon : root.nickname.slice(0, 1).toUpperCase()
            color: Commons.Color.accent
            font.family: Commons.Style.fontFamily
            font.pixelSize: root.avatarIcon !== "" ? 64 : 68
            font.weight: Font.Light
          }
        }
      }

      // Right side: Nickname, level, directions
      Column {
        id: rightCol
        x: hero.width * 0.45; y: 22; width: hero.width * 0.51; spacing: 10

        Row {
          width: parent.width
          Text {
            width: parent.width - 78
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.nickname
            color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 24; font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
          }
          Rectangle {
            width: 74; height: 24; radius: 3
            color: root.editMode ? Commons.Color.accent : "transparent"
            border.width: 1; border.color: root.editMode ? Commons.Color.accent : root.line
            anchors.verticalCenter: parent.verticalCenter
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: root.editMode ? root.tr("profile.done") : root.tr("profile.edit")
              color: root.editMode ? Commons.Color.background : Commons.Color.foreground
              font.family: Commons.Style.fontFamily; font.pixelSize: 10
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editMode = !root.editMode }
          }
        }

        Text { textFormat: Text.PlainText; text: root.tr("profile.subtitle"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 12 }

        Row {
          width: parent.width; height: 34
          Text { anchors.bottom: parent.bottom; width: parent.width * 0.45; textFormat: Text.PlainText; text: root.tr("profile.level"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
          Text { width: parent.width * 0.55; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: String(root.level); color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 30 }
        }
        Rectangle {
          width: parent.width; height: 9; radius: 4; color: root.line
          Rectangle { width: parent.width * root.levelSeconds / 18000; height: parent.height; radius: 4; color: Commons.Color.accent }
        }
        Text { width: parent.width; horizontalAlignment: Text.AlignRight; textFormat: Text.PlainText; text: root.time(root.levelSeconds) + " / 5 " + root.tr("unit.h"); color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        Rectangle { width: parent.width; height: 1; color: root.line }
        Text { textFormat: Text.PlainText; text: root.tr("profile.directions"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }

        Repeater {
          model: root.directions
          Column {
            required property string modelData
            width: parent.width; spacing: 5
            Row {
              width: parent.width; height: 24; spacing: 4
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: root.editMode && root.directions.length > 1 ? parent.width * 0.56 : parent.width * 0.64
                textFormat: Text.PlainText; text: modelData; elide: Text.ElideRight
                color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: root.editMode && root.directions.length > 1 ? parent.width * 0.30 : parent.width * 0.36
                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText; text: root.time(root.seconds(modelData))
                color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11
              }
              Rectangle {
                visible: root.editMode && root.directions.length > 1
                width: 20; height: 20; radius: 3; color: "transparent"; border.width: 1; border.color: root.line
                anchors.verticalCenter: parent.verticalCenter
                Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "×"; color: root.muted; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.removeDirection(modelData) }
              }
            }
            Rectangle { width: parent.width; height: 1; color: root.line }
          }
        }
      }
    }

    // Inline customization panel (visible when Edit is toggled)
    Rectangle {
      visible: root.editMode
      width: parent.width
      height: editCol.implicitHeight + 24
      radius: 5
      color: root.panel; border.width: 1; border.color: Commons.Color.accent

      Column {
        id: editCol
        x: 12; y: 12; width: parent.width - 24; spacing: 10

        Text { textFormat: Text.PlainText; text: root.tr("profile.nicknameLabel"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        TextField {
          id: nickField
          width: parent.width; height: 32
          placeholderText: root.tr("profile.nicknamePlaceholder")
          text: root.nickname
          color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12; selectByMouse: true
          background: Rectangle { color: Commons.Color.background; border.width: 1; border.color: root.line; radius: 3 }
          onEditingFinished: if (root.backend && text.trim()) root.backend.setNickname(text)
          onAccepted: focus = false
        }

        Text { textFormat: Text.PlainText; text: root.tr("profile.avatarLabel"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        Row {
          width: parent.width; spacing: 6
          Repeater {
            model: [
              { label: root.tr("profile.avatarMonogram"), val: "monogram" },
              { label: "󰔟", val: "icon:󰔟" },
              { label: "󰊠", val: "icon:󰊠" },
              { label: "󰚩", val: "icon:󰚩" },
              { label: "󰌽", val: "icon:󰌽" }
            ]
            Rectangle {
              required property var modelData
              required property int index
              width: index === 0 ? 110 : 40; height: 30; radius: 3
              color: root.avatarValue === modelData.val ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.18) : "transparent"
              border.width: 1; border.color: root.avatarValue === modelData.val ? Commons.Color.accent : root.line
              Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.label; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: index === 0 ? 11 : 15 }
              MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.backend) root.backend.setAvatar(modelData.val) }
            }
          }
        }
        TextField {
          id: avatarPathField
          width: parent.width; height: 32
          placeholderText: root.tr("profile.avatarImagePlaceholder")
          text: root.isImageAvatar ? root.avatarValue : ""
          color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 11; selectByMouse: true
          background: Rectangle { color: Commons.Color.background; border.width: 1; border.color: root.line; radius: 3 }
          onEditingFinished: if (root.backend && text.trim()) root.backend.setAvatar(text.trim())
          onAccepted: focus = false
        }

        Text { textFormat: Text.PlainText; text: root.tr("profile.directions"); color: Commons.Color.accent; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
        Row {
          width: parent.width; spacing: 6
          TextField {
            id: newDirField
            width: parent.width - 96; height: 32
            placeholderText: root.tr("profile.addDirectionPlaceholder")
            color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 12; selectByMouse: true
            background: Rectangle { color: Commons.Color.background; border.width: 1; border.color: root.line; radius: 3 }
            onAccepted: {
              if (root.backend && text.trim()) {
                root.backend.addDirection(text.trim())
                text = ""
              }
            }
          }
          Rectangle {
            width: 90; height: 32; radius: 3
            color: newDirField.text.trim() ? Commons.Color.accent : root.line
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: root.tr("profile.addBtn"); color: Commons.Color.background; font.family: Commons.Style.fontFamily; font.pixelSize: 11 }
            MouseArea {
              anchors.fill: parent
              enabled: newDirField.text.trim().length > 0
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (root.backend && newDirField.text.trim()) {
                  root.backend.addDirection(newDirField.text.trim())
                  newDirField.text = ""
                }
              }
            }
          }
        }
      }
    }

    Grid {
      width: parent.width; columns: 2; columnSpacing: 8; rowSpacing: 8
      Repeater {
        model: [
          { icon: "◷", value: root.time(s.all), label: root.tr("profile.totalFocus"), sub: s.firstDay ? root.tr("stat.since").arg(root.formatDate(s.firstDay)) : "" },
          { icon: "◷", value: root.time(s.dailyAvg), label: root.tr("profile.dailyAvg"), sub: "" },
          { icon: "▥", value: String(s.sessions || 0), label: root.tr("profile.sessions"), sub: "" },
          { icon: "♨", value: root.tr("profile.daysUnit").arg(s.streak || 0), label: root.tr("profile.streak"), sub: "" }
        ]
        Rectangle {
          required property var modelData
          width: (body.width - 8) / 2; height: 74; radius: 4
          color: root.panel; border.width: 1; border.color: root.line
          Column {
            anchors.centerIn: parent; spacing: 4
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.icon + "  " + modelData.value; color: Commons.Color.foreground; font.family: Commons.Style.fontFamily; font.pixelSize: 16 }
            Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: root.muted; font.family: Commons.Style.fontFamily; font.pixelSize: 10 }
            Text { visible: !!modelData.sub; textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; text: modelData.sub || ""; color: root.muted; opacity: 0.72; font.family: Commons.Style.fontFamily; font.pixelSize: 9 }
          }
        }
      }
    }
  }
}
