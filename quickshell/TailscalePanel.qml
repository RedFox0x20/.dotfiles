// The computers on the Tailscale network, with buttons to connect to the services that
// answer on them. shell.qml puts it in a popup; preview.qml renders it to an image.
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

Rectangle {
  id: root

  required property var tailscaleState // of Tailscale; see TailscaleHosts.qml
  required property var hosts
  property real maximumHeight: 800
  required property color background
  required property color foreground
  required property color mutedColor
  required property color accent

  signal connect(service: var)

  readonly property string message: tailscaleState === null ? "Checking…"
    : tailscaleState === "Running" ? ""
    : tailscaleState === "NeedsLogin" ? "Sign in with: tailscale up"
    : tailscaleState === "" ? "Tailscale is not running" : "Tailscale is off"

  // The address, and when an offline computer was last there
  function detail(host: var): string {
    if (host.self) return `${host.address} · This computer`;
    if (host.online) return host.address;
    const seen = new Date(host.lastSeen);
    return `${host.address} · ${isNaN(seen) ? "Offline" : `Offline since ${Qt.formatDateTime(seen, "d MMM yy HH:mm")}`}`;
  }

  implicitWidth: 520
  implicitHeight: Math.min(rows.height + 16, maximumHeight)
  radius: 10
  color: background
  border.width: 1
  border.color: Qt.lighter(background, 1.8)

  Flickable {
    anchors.fill: parent
    anchors.margins: 8
    contentHeight: rows.height
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    Column {
      id: rows

      width: parent.width
      spacing: 4

      Item {
        visible: root.message !== ""
        width: rows.width
        height: 44

        BarText {
          x: 8
          anchors.verticalCenter: parent.verticalCenter
          text: root.message
          color: root.mutedColor
        }
      }

      Repeater {
        model: root.message ? 0 : root.hosts.length // not the hosts, which would recreate the rows each time

        // Click to copy the address
        Rectangle {
          id: row

          required property int index
          readonly property var host: root.hosts[index] ?? ({ name: "", address: "", lastSeen: "", services: [] })

          width: rows.width
          height: 48
          radius: 6
          color: rowHover.hovered ? Qt.lighter(root.background, 1.3) : "transparent"

          HoverHandler {
            id: rowHover
          }

          MouseArea {
            anchors.fill: parent
            onClicked: {
              Quickshell.execDetached(["wl-copy", "--", row.host.address]);
              copied.restart();
            }
          }

          Timer {
            id: copied
            interval: 1000
          }

          Rectangle {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: 4
            color: row.host.online ? root.accent : "transparent"
            border.width: row.host.online ? 0 : 1
            border.color: root.mutedColor
          }

          Column {
            anchors.left: parent.left
            anchors.leftMargin: 28
            anchors.right: buttons.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter

            BarText {
              width: parent.width
              elide: Text.ElideRight
              text: row.host.name
              textFormat: Text.PlainText
              color: row.host.online ? root.foreground : root.mutedColor
            }

            BarText {
              width: parent.width
              elide: Text.ElideRight
              text: copied.running ? "Copied" : root.detail(row.host)
              textFormat: Text.PlainText
              color: copied.running ? root.accent : root.mutedColor
              font.pixelSize: 13
            }
          }

          Row {
            id: buttons

            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            BarText {
              visible: row.host.online && !row.host.self && row.host.services === null
              text: "Checking…"
              color: root.mutedColor
              font.pixelSize: 13
            }

            Repeater {
              model: row.host.online ? row.host.services ?? [] : []

              Rectangle {
                id: button

                required property var modelData

                width: label.width + 20
                height: 28
                radius: 6
                color: Qt.lighter(root.background, hover.hovered ? 2.2 : 1.8)

                BarText {
                  id: label
                  anchors.centerIn: parent
                  text: button.modelData.label
                  color: root.foreground
                  font.pixelSize: 14
                }

                HoverHandler {
                  id: hover
                }

                MouseArea {
                  anchors.fill: parent
                  onClicked: root.connect(button.modelData)
                }
              }
            }
          }
        }
      }
    }
  }
}
