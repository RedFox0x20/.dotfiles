// The services in the bar, each with a dot: filled when running, an outline when
// stopped, red when failed. Click to open the panel (ServicePanel.qml).
pragma ComponentBehavior: Bound

import QtQuick

Row {
  id: root

  required property var services // see SystemStatus.qml
  required property string fontFamily
  required property int fontSize
  required property color foreground
  required property color mutedColor
  required property color accent
  required property color failedColor

  signal clicked

  spacing: 14

  Repeater {
    model: root.services

    Row {
      id: service

      required property var modelData
      readonly property bool running: modelData.state === "active"
      readonly property bool failed: modelData.state === "failed"

      spacing: 6

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: service.running ? root.accent : service.failed ? root.failedColor : "transparent"
        border.width: service.running || service.failed ? 0 : 1
        border.color: root.mutedColor
      }

      Text {
        text: service.modelData.label
        color: service.running ? root.foreground : service.failed ? root.failedColor : root.mutedColor
        font.family: root.fontFamily
        font.pixelSize: root.fontSize
      }

      TapHandler {
        onTapped: root.clicked()
      }
    }
  }
}
