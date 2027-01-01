// Turns Tailscale on and off, and lists its computers, with buttons to send the internet
// traffic through them and to connect to the services that answer. shell.qml puts it in a
// popup; preview.qml renders it to an image.
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

Rectangle {
  id: root

  required property var tailscale // TailscaleHosts.qml, or made-up values with the same names
  required property var theme // the colors and icon font of shell.qml
  property real maximumHeight: Infinity

  // An application was opened, so the panel can go
  signal opened

  // The address, and when an offline computer was last there
  function detail(host: var): string {
    if (host.self) return `${host.address} · This computer`;
    if (host.online) return host.address;
    const seen = new Date(host.lastSeen);
    return `${host.address} · ${isNaN(seen) ? "Offline" : `Offline since ${Qt.formatDateTime(seen, "d MMM yy HH:mm")}`}`;
  }

  component PanelButton: Rectangle {
    id: button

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
      text: button.label
      color: button.highlighted ? button.theme.background : button.theme.foreground
      font.pixelSize: 14
    }

    HoverHandler {
      id: hover
    }

    MouseArea {
      anchors.fill: parent
      onClicked: button.clicked()
    }
  }

  implicitWidth: 600
  implicitHeight: Math.min(rows.height + 24, maximumHeight)
  radius: 10
  color: theme.background
  border.width: 1
  border.color: Qt.lighter(theme.background, 1.8)

  Flickable {
    anchors.fill: parent
    anchors.margins: 12
    contentHeight: rows.height
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    Column {
      id: rows

      width: parent.width
      spacing: 4

      ControlTile {
        width: rows.width
        theme: root.theme
        icon: "\u{f0582}"
        title: "Tailscale"
        status: root.tailscale.summary
        on: root.tailscale.on
        canSwitch: root.tailscale.canSwitch
        canClick: false
        onSwitched: on => root.tailscale.setOn(on)
      }

      Repeater {
        // Not the hosts, which would recreate the rows each time
        model: root.tailscale.on ? root.tailscale.hosts.length : 0

        // Click to copy the address
        Rectangle {
          id: row

          required property int index
          readonly property var host: root.tailscale.hosts[index] ?? ({ name: "", address: "", lastSeen: "" })
          readonly property bool connectable: host.online === true && !host.self
          readonly property var services: root.tailscale.services[host.address]

          width: rows.width
          height: 48
          radius: 6
          color: rowHover.hovered ? Qt.lighter(root.theme.background, 1.3) : "transparent"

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
            color: row.host.online ? root.theme.accent : "transparent"
            border.width: row.host.online ? 0 : 1
            border.color: root.theme.muted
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
              color: row.host.online ? root.theme.foreground : root.theme.muted
            }

            BarText {
              width: parent.width
              elide: Text.ElideRight
              text: copied.running ? "Copied" : root.detail(row.host)
              textFormat: Text.PlainText
              color: copied.running ? root.theme.accent : root.theme.muted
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
              visible: row.connectable && row.services === undefined
              anchors.verticalCenter: parent.verticalCenter
              text: "Checking…"
              color: root.theme.muted
              font.pixelSize: 13
            }

            Repeater {
              model: row.connectable ? row.services ?? [] : []

              PanelButton {
                required property var modelData

                theme: root.theme
                label: modelData.label
                onClicked: {
                  root.tailscale.connect(modelData);
                  root.opened();
                }
              }
            }

            // Also stops one that went offline, as nothing gets through until then
            PanelButton {
              visible: row.host.isExit === true || (row.connectable && row.host.offersExit === true)
              enabled: !root.tailscale.busy
              opacity: enabled ? 1 : 0.4
              theme: root.theme
              label: row.host.isExit ? "Stop exit" : "Use as exit"
              highlighted: row.host.isExit === true
              onClicked: root.tailscale.setExitNode(row.host.isExit ? "" : row.host.address)
            }
          }
        }
      }
    }
  }
}
