// A button in the rows of TailscalePanel.qml.
import QtQuick

Rectangle {
  id: root

  required property var theme
  required property string label
  property bool highlighted: false

  signal clicked

  width: labelText.width + 20
  height: 28
  radius: 6
  color: highlighted ? Qt.lighter(theme.accent, hover.hovered ? 1.1 : 1) : Qt.lighter(theme.background, hover.hovered ? 2.2 : 1.8)

  BarText {
    id: labelText
    anchors.centerIn: parent
    text: root.label
    color: root.highlighted ? root.theme.background : root.theme.foreground
    font.pixelSize: 14
  }

  HoverHandler {
    id: hover
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.clicked()
  }
}
