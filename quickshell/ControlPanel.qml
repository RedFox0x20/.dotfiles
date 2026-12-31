// The control panel: WiFi, Bluetooth, Tailscale, sound, brightness and storage. shell.qml
// opens it in the top right corner; preview.qml renders it to an image.
pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
  id: root

  required property var controls // Controls.qml, or made-up values with the same names
  required property var theme // the colors and icon font of shell.qml
  property real maximumHeight: Infinity

  // While these are on, the panel shouldn't close
  readonly property bool typing: controls.askPassword !== ""
  property bool dragging: false

  function size(bytes: real): string {
    return bytes >= 1e12 ? `${(bytes / 1e12).toFixed(1)} TB` : `${Math.round(bytes / 1e9)} GB`;
  }

  implicitWidth: 380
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
      spacing: 6

      // WiFi

      ControlTile {
        width: rows.width
        visible: root.controls.wifi.available
        theme: root.theme
        icon: on ? "\u{f05a9}" : "\u{f05aa}"
        title: "WiFi"
        status: on ? root.controls.wifi.network || "Not connected" : "Off"
        on: root.controls.wifi.enabled
        unfolded: root.controls.section === "wifi"
        onClicked: root.controls.toggleSection("wifi")
        onSwitched: on => root.controls.setWifi(on)
      }

      Column {
        width: rows.width
        visible: root.controls.section === "wifi" && root.controls.wifi.enabled

        BarText {
          visible: text !== ""
          leftPadding: 14
          width: parent.width
          height: 30
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
          text: root.controls.wifiError || (root.controls.networks.length === 0 ? "Searching…" : "")
          textFormat: Text.PlainText
          color: root.controls.wifiError ? root.theme.failed : root.theme.muted
          font.pixelSize: 13
        }

        // The password of a new network
        Rectangle {
          visible: root.typing
          width: parent.width
          height: 40
          radius: 6
          color: Qt.lighter(root.theme.background, 1.5)
          border.width: 1
          border.color: root.theme.accent

          TextInput {
            id: password

            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            clip: true
            color: root.theme.foreground
            font.family: "Inter"
            font.pixelSize: 15
            onVisibleChanged: {
              clear();
              if (visible) forceActiveFocus();
            }
            // WPA passwords have at least 8 characters
            onAccepted: if (text.length >= 8) root.controls.submitPassword(text)
            Keys.onEscapePressed: root.controls.askPassword = ""

            BarText {
              anchors.fill: parent
              visible: password.text === ""
              verticalAlignment: Text.AlignVCenter
              elide: Text.ElideRight
              text: `Password for ${root.controls.askPassword}`
              textFormat: Text.PlainText
              color: root.theme.muted
              font.pixelSize: 15
            }
          }
        }

        Repeater {
          // Not the networks, which would recreate the lines each time. Same below.
          model: root.controls.networks.length

          ControlItem {
            required property int index
            readonly property var network: root.controls.networks[index]

            width: rows.width
            theme: root.theme
            name: network?.name ?? ""
            highlighted: network?.connected ?? false
            detail: !network ? "" : network.busy ? "Waiting…" : [
              network.connected ? "Connected" : network.known ? "Saved" : network.secured ? "" : "Open",
              `${network.signal * 25}%`
            ].filter(text => text).join(" · ")
            onClicked: root.controls.toggleNetwork(network.name)
          }
        }
      }

      // Bluetooth

      ControlTile {
        width: rows.width
        visible: root.controls.bluetooth.available
        theme: root.theme
        icon: on ? "\u{f00af}" : "\u{f00b2}"
        title: "Bluetooth"
        status: on ? root.controls.bluetooth.connected.join(", ") || "Not connected" : "Off"
        on: root.controls.bluetooth.enabled
        unfolded: root.controls.section === "bluetooth"
        onClicked: root.controls.toggleSection("bluetooth")
        onSwitched: on => root.controls.setBluetooth(on)
      }

      Column {
        width: rows.width
        visible: root.controls.section === "bluetooth" && root.controls.bluetooth.enabled

        Repeater {
          model: root.controls.bluetoothDevices.length

          ControlItem {
            required property int index
            readonly property var device: root.controls.bluetoothDevices[index]

            width: rows.width
            theme: root.theme
            name: device?.name ?? ""
            highlighted: device?.connected ?? false
            dimmed: !device?.paired
            detail: !device ? "" : device.busy ? "Waiting…" : [
              device.connected ? "Connected" : device.paired ? "" : "Pair",
              typeof device.battery === "number" ? `${device.battery}%` : ""
            ].filter(text => text).join(" · ")
            onClicked: if (!device.busy) root.controls.toggleBluetoothDevice(device.id)
          }
        }

        ControlItem {
          readonly property bool searching: root.controls.bluetooth.discovering

          width: rows.width
          theme: root.theme
          dimmed: true
          name: searching ? "Searching… Click to stop" : "Search for new devices"
          button: "Settings"
          onClicked: root.controls.scanBluetooth(!searching)
          onButtonClicked: root.controls.run(["blueman-manager"])
        }
      }

      // Tailscale

      ControlTile {
        width: rows.width
        theme: root.theme
        icon: "\u{f0582}"
        title: "Tailscale"
        status: {
          const tailscale = root.controls.tailscale;
          if (!tailscale.available) return "Not running";
          if (tailscale.busy) return "Waiting…";
          if (tailscale.needsLogin) return "Sign in with: tailscale up";
          if (!on) return "Off";
          const exit = root.controls.tailscaleDevices.find(device => device.isExit);
          const online = root.controls.tailscaleDevices.filter(device => device.online).length;
          return exit ? `Internet through ${exit.name}` : `${online} ${online === 1 ? "device" : "devices"} online`;
        }
        on: root.controls.tailscale.running
        canSwitch: root.controls.tailscale.available && !root.controls.tailscale.busy && !root.controls.tailscale.needsLogin
        unfolded: root.controls.section === "tailscale"
        onClicked: root.controls.toggleSection("tailscale")
        onSwitched: on => root.controls.setTailscale(on)
      }

      Column {
        width: rows.width
        visible: root.controls.section === "tailscale" && root.controls.tailscale.running

        Repeater {
          model: root.controls.tailscaleDevices.length

          // Click to copy the address
          ControlItem {
            id: peer

            required property int index
            readonly property var device: root.controls.tailscaleDevices[index]

            width: rows.width
            theme: root.theme
            name: device?.name ?? ""
            highlighted: copied.running
            dimmed: !device?.online
            detail: copied.running ? "Copied" : device?.address ?? ""
            button: device?.isExit ? "Stop exit" : device?.offersExit && device.online ? "Use as exit" : ""
            onClicked: {
              root.controls.copy(device.address);
              copied.restart();
            }
            onButtonClicked: root.controls.setExitNode(device.isExit ? "" : device.address)

            Timer {
              id: copied
              interval: 1000
            }
          }
        }
      }

      // Sound

      ControlSlider {
        width: rows.width
        visible: root.controls.output.available
        theme: root.theme
        icon: muted ? "\u{f0581}" : "\u{f057e}"
        name: root.controls.output.name
        value: root.controls.output.volume
        muted: root.controls.output.muted
        canUnfold: true
        unfolded: root.controls.section === "output"
        onDraggingChanged: root.dragging = dragging
        onMoved: value => root.controls.setVolume("output", value)
        onIconClicked: root.controls.toggleMuted("output")
        onNameClicked: root.controls.toggleSection("output")
      }

      Column {
        width: rows.width
        visible: root.controls.section === "output"

        Repeater {
          model: root.controls.outputs.length

          ControlItem {
            required property int index
            readonly property var device: root.controls.outputs[index]

            width: rows.width
            theme: root.theme
            name: device?.name ?? ""
            highlighted: device?.current ?? false
            onClicked: root.controls.chooseAudio("output", device.id)
          }
        }

        ControlItem {
          width: rows.width
          theme: root.theme
          dimmed: true
          name: "Volume of each application"
          onClicked: root.controls.run(["pavucontrol"])
        }
      }

      ControlSlider {
        width: rows.width
        visible: root.controls.input.available
        theme: root.theme
        icon: muted ? "\u{f036d}" : "\u{f036c}"
        name: root.controls.input.name
        value: root.controls.input.volume
        muted: root.controls.input.muted
        canUnfold: true
        unfolded: root.controls.section === "input"
        onDraggingChanged: root.dragging = dragging
        onMoved: value => root.controls.setVolume("input", value)
        onIconClicked: root.controls.toggleMuted("input")
        onNameClicked: root.controls.toggleSection("input")
      }

      Column {
        width: rows.width
        visible: root.controls.section === "input"

        Repeater {
          model: root.controls.inputs.length

          ControlItem {
            required property int index
            readonly property var device: root.controls.inputs[index]

            width: rows.width
            theme: root.theme
            name: device?.name ?? ""
            highlighted: device?.current ?? false
            onClicked: root.controls.chooseAudio("input", device.id)
          }
        }
      }

      // Brightness

      Repeater {
        model: root.controls.monitors.length

        ControlSlider {
          required property int index
          readonly property var monitor: root.controls.monitors[index]

          width: rows.width
          theme: root.theme
          icon: "\u{f00e0}"
          name: `Brightness of ${monitor?.name ?? ""}`
          value: (monitor?.brightness ?? 0) / 100
          onDraggingChanged: root.dragging = dragging
          onMoved: value => root.controls.setBrightness(monitor.bus, Math.round(value * 100))
        }
      }

      ControlCard {
        id: noBrightness

        width: rows.width
        visible: root.controls.monitors.length === 0
        theme: root.theme
        icon: "\u{f00e0}"
        iconColor: root.theme.muted

        Column {
          x: noBrightness.contentX
          width: parent.width - x - noBrightness.contentMargin
          anchors.verticalCenter: parent.verticalCenter

          BarText {
            text: "Brightness"
            color: root.theme.foreground
          }

          BarText {
            width: parent.width
            elide: Text.ElideRight
            text: root.controls.brightnessError || "Reading…"
            textFormat: Text.PlainText
            color: root.theme.muted
            font.pixelSize: 13
          }
        }
      }

      // Storage

      Repeater {
        model: root.controls.drives.length

        // Click to open in the file manager
        ControlCard {
          id: driveItem

          required property int index
          readonly property var drive: root.controls.drives[index]
          readonly property color usageColor: drive?.usage >= 90 ? root.theme.failed : root.theme.accent

          width: rows.width
          theme: root.theme
          icon: "\u{f02ca}"
          iconColor: usageColor
          highlighted: driveHover.hovered

          HoverHandler {
            id: driveHover
          }

          MouseArea {
            anchors.fill: parent
            onClicked: root.controls.openDrive(driveItem.drive.path)
          }

          BarText {
            x: driveItem.contentX
            width: free.x - x - 10
            anchors.verticalCenter: free.verticalCenter
            elide: Text.ElideRight
            text: driveItem.drive?.name ?? ""
            textFormat: Text.PlainText
            color: root.theme.foreground
            font.pixelSize: 15
          }

          BarText {
            id: free
            anchors.right: usageBar.right
            y: 9
            text: driveItem.drive ? `${root.size(driveItem.drive.free)} free of ${root.size(driveItem.drive.size)}` : ""
            color: root.theme.muted
            font.pixelSize: 13
          }

          Rectangle {
            id: usageBar
            x: driveItem.contentX
            y: 34
            width: parent.width - x - driveItem.contentMargin
            height: 6
            radius: 3
            color: Qt.lighter(root.theme.background, 2)

            Rectangle {
              width: parent.width * (driveItem.drive?.usage ?? 0) / 100
              height: parent.height
              radius: parent.radius
              color: driveItem.usageColor
            }
          }
        }
      }
    }
  }
}
