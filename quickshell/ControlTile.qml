// A part of the control panel with a switch, such as WiFi. Click it to unfold its list.
import QtQuick

Rectangle {
  id: root

  required property var theme // the colors and icon font of shell.qml
  required property string icon
  required property string title
  required property string status
  required property bool on
  property bool canSwitch: true
  property bool unfolded: false

  signal clicked
  signal switched(on: bool)

  implicitHeight: 54
  radius: 8
  color: Qt.lighter(theme.background, hover.hovered || unfolded ? 1.5 : 1.25)

  HoverHandler {
    id: hover
  }

  // Not over the switch
  MouseArea {
    anchors.fill: parent
    anchors.rightMargin: 66
    onClicked: root.clicked()
  }

  Text {
    id: iconText
    x: 14
    width: 24
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignHCenter
    text: root.icon
    color: root.on ? root.theme.accent : root.theme.muted
    font.family: root.theme.fontFamily
    font.pixelSize: 22
  }

  Column {
    anchors.left: iconText.right
    anchors.leftMargin: 14
    anchors.right: parent.right
    anchors.rightMargin: 74
    anchors.verticalCenter: parent.verticalCenter

    BarText {
      text: root.title
      color: root.theme.foreground
    }

    BarText {
      width: parent.width
      elide: Text.ElideRight
      text: root.status
      textFormat: Text.PlainText
      color: root.theme.muted
      font.pixelSize: 13
    }
  }

  Rectangle {
    anchors.right: parent.right
    anchors.rightMargin: 14
    anchors.verticalCenter: parent.verticalCenter
    width: 42
    height: 24
    radius: 12
    opacity: root.canSwitch ? 1 : 0.4
    color: root.on ? root.theme.accent : Qt.lighter(root.theme.background, 2)

    Rectangle {
      x: root.on ? parent.width - width - 3 : 3
      y: 3
      width: 18
      height: 18
      radius: 9
      color: root.on ? root.theme.background : root.theme.foreground

      Behavior on x {
        NumberAnimation { duration: 120 }
      }
    }

    MouseArea {
      anchors.fill: parent
      anchors.margins: -10 // easier to hit
      enabled: root.canSwitch
      onClicked: root.switched(!root.on)
    }
  }
}
