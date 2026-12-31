// The background and icon that the parts of the control panel have in common, so that
// their edges and sizes match.
import QtQuick

Rectangle {
  id: root

  required property var theme // the colors and icon font of shell.qml
  required property string icon
  property color iconColor: theme.accent
  property bool highlighted: false

  // Where the content next to the icon starts, and its distance from the right edge
  readonly property real contentX: 52
  readonly property real contentMargin: 14

  implicitHeight: 54
  radius: 8
  color: Qt.lighter(theme.background, highlighted ? 1.5 : 1.25)

  Text {
    x: 14
    width: 24
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignHCenter
    text: root.icon
    color: root.iconColor
    font.family: root.theme.fontFamily
    font.pixelSize: 22
  }
}
