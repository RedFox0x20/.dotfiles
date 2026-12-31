// A line in the lists of the control panel, such as a WiFi network. Can have a button.
import QtQuick

Rectangle {
  id: root

  required property var theme // the colors and icon font of shell.qml
  required property string name
  property string detail: ""
  property string button: ""
  property bool highlighted: false
  property bool dimmed: false

  signal clicked
  signal buttonClicked

  implicitHeight: 34
  radius: 6
  color: hover.hovered ? Qt.lighter(theme.background, 1.5) : "transparent"

  HoverHandler {
    id: hover
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.clicked()
  }

  BarText {
    anchors.left: parent.left
    anchors.leftMargin: 14
    anchors.right: detailText.left
    anchors.rightMargin: 10
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideRight
    text: root.name
    textFormat: Text.PlainText
    color: root.highlighted ? root.theme.accent : root.dimmed ? root.theme.muted : root.theme.foreground
    font.pixelSize: 15
  }

  BarText {
    id: detailText
    anchors.right: buttonBox.visible ? buttonBox.left : parent.right
    anchors.rightMargin: buttonBox.visible ? 8 : 14
    anchors.verticalCenter: parent.verticalCenter
    text: root.detail
    textFormat: Text.PlainText
    color: root.theme.muted
    font.pixelSize: 13
  }

  Rectangle {
    id: buttonBox

    visible: root.button !== ""
    anchors.right: parent.right
    anchors.rightMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    width: buttonText.width + 20
    height: 26
    radius: 6
    color: Qt.lighter(root.theme.background, buttonHover.hovered ? 2.2 : 1.8)

    BarText {
      id: buttonText
      anchors.centerIn: parent
      text: root.button
      color: root.theme.foreground
      font.pixelSize: 13
    }

    HoverHandler {
      id: buttonHover
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.buttonClicked()
    }
  }
}
