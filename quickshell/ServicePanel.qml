// Starts and stops the services shown in the bar. shell.qml puts it in a popup;
// preview.qml renders it to an image.
pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
  id: root

  required property var services // see SystemStatus.qml
  required property string busy
  required property string fontFamily
  required property int fontSize
  required property color background
  required property color foreground
  required property color mutedColor
  required property color accent
  required property color failedColor

  signal setRunning(service: var, run: bool)

  readonly property var stateNames: ({
    active: "Running",
    inactive: "Stopped",
    failed: "Failed",
    activating: "Starting",
    deactivating: "Stopping"
  })

  implicitWidth: 340
  implicitHeight: rows.height + 24
  radius: 10
  color: background
  border.width: 1
  border.color: Qt.lighter(background, 1.8)

  Column {
    id: rows

    anchors.centerIn: parent
    width: parent.width - 32
    spacing: 4

    Repeater {
      model: root.services

      Item {
        id: row

        required property var modelData
        // Starting counts, so that a service that keeps failing can be stopped
        readonly property bool running: ["active", "activating", "reloading"].includes(modelData.state)

        width: rows.width
        height: 36

        Column {
          anchors.verticalCenter: parent.verticalCenter

          Text {
            text: row.modelData.name
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
          }

          // The application that provides an agent
          Text {
            visible: text !== ""
            width: rows.width - 80 // up to the button
            elide: Text.ElideRight
            text: row.modelData.provider ?? ""
            textFormat: Text.PlainText
            color: root.mutedColor
            font.family: root.fontFamily
            font.pixelSize: root.fontSize - 3
          }
        }

        Text {
          x: 130
          y: row.modelData.provider ? 0 : (row.height - height) / 2 // next to the name
          text: root.busy === row.modelData.id ? "Waiting…" : root.stateNames[row.modelData.state] ?? "Unknown"
          color: row.modelData.state === "failed" ? root.failedColor
            : row.modelData.state === "active" ? root.accent : root.mutedColor
          font.family: root.fontFamily
          font.pixelSize: root.fontSize
        }

        Rectangle {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: 70
          height: 28
          radius: 6
          opacity: root.busy ? 0.4 : 1
          color: Qt.lighter(root.background, hover.hovered && !root.busy ? 1.8 : 1.4)

          Text {
            anchors.centerIn: parent
            text: row.running ? "Stop" : "Start"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
          }

          HoverHandler {
            id: hover
          }

          TapHandler {
            enabled: !root.busy
            onTapped: root.setRunning(row.modelData, !row.running)
          }
        }
      }
    }
  }
}
