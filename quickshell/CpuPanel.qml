// How busy each processor core is, with a bar for each of its threads. shell.qml puts
// it in a popup; preview.qml renders it to an image.
//
// The temperature is of the whole processor: AMD's sensors, as read by the kernel, have
// none for each core.
pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
  id: root

  required property var cpu // see system-usage.py
  required property real hot // the temperature where the text turns red
  required property color background
  required property color foreground
  required property color mutedColor
  required property color accent
  required property color failedColor

  readonly property var cores: cpu?.cores ?? []

  function percent(usage: var): string {
    return typeof usage === "number" ? `${usage}%` : "–";
  }

  implicitWidth: 300
  implicitHeight: rows.height + 28
  radius: 10
  color: background
  border.width: 1
  border.color: Qt.lighter(background, 1.8)

  Column {
    id: rows

    anchors.centerIn: parent
    width: parent.width - 32
    spacing: 6

    Item {
      width: rows.width
      height: 26

      BarText {
        text: "All cores"
        color: root.foreground
      }

      BarText {
        anchors.right: parent.right
        anchors.rightMargin: 60
        visible: typeof root.cpu?.temperature === "number"
        text: `${root.cpu?.temperature}°`
        color: root.cpu?.temperature >= root.hot ? root.failedColor : root.foreground
      }

      BarText {
        anchors.right: parent.right
        text: root.percent(root.cpu?.usage)
        color: root.foreground
      }
    }

    Repeater {
      model: root.cores.length // not the cores, which would recreate the rows each time

      Item {
        id: row

        required property int index
        readonly property var core: root.cores[index]
        readonly property var threads: core?.threads ?? []

        width: rows.width
        height: 24

        BarText {
          anchors.verticalCenter: parent.verticalCenter
          text: `Core ${row.index + 1}`
          color: root.mutedColor
        }

        Column {
          x: 72
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - x - 56
          spacing: 3

          Repeater {
            model: row.threads.length

            Rectangle {
              id: track

              required property int index

              width: parent?.width ?? 0
              height: 5
              radius: 2.5
              color: Qt.lighter(root.background, 1.6)

              Rectangle {
                width: parent.width * (row.threads[track.index] ?? 0) / 100
                height: parent.height
                radius: parent.radius
                color: root.accent
              }
            }
          }
        }

        BarText {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: root.percent(row.core?.usage)
          color: root.foreground
        }
      }
    }
  }
}
