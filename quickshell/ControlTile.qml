// A part of the control panel with a switch, such as WiFi. Click it to unfold its list.
// Also the top of TailscalePanel.qml, where only the switch can be clicked.
import QtQuick

ControlCard {
  id: root

  required property string title
  required property string status
  required property bool on
  property bool canSwitch: true
  property bool canClick: true
  property bool unfolded: false

  signal clicked
  signal switched(on: bool)

  iconColor: on ? theme.accent : theme.muted
  highlighted: (canClick && hover.hovered) || unfolded

  HoverHandler {
    id: hover
  }

  // Not over the switch
  MouseArea {
    anchors.fill: parent
    anchors.rightMargin: 66
    enabled: root.canClick
    onClicked: root.clicked()
  }

  Column {
    x: root.contentX
    width: parent.width - x - 74 // up to the switch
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
    anchors.rightMargin: root.contentMargin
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
