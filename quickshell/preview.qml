// Renders the power menu, the screenshot interface or part of the bar to an image, without showing a window. Used by scripts/preview.sh; the bar doesn't load this file.
import Quickshell
import QtQuick

ShellRoot {
  id: root

  readonly property string view: Quickshell.env("PREVIEW_VIEW") ?? "power-menu"
  readonly property var services: [
    { id: "ssh", label: "SSH", name: "SSH server", state: "inactive" },
    { id: "vnc", label: "VNC", name: "VNC server", state: "failed" },
    { id: "ssh-agent", label: "SSH agent", name: "SSH agent", state: "active", provider: "Key Manager" },
    { id: "gpg-agent", label: "GPG agent", name: "GPG agent", state: "active", provider: "GnuPG (when needed)" }
  ]

  FloatingWindow {
    implicitWidth: 960
    implicitHeight: 540

    PowerMenu {
      id: menu

      visible: root.view === "power-menu"
      anchors.fill: parent
      fontFamily: "JetBrainsMono Nerd Font"
      background: "#1e212a"
      foreground: "#e6e8ee"
      muted: "#8b91a3"
      accent: "#ff8cc6"
      current: Number(Quickshell.env("PREVIEW_SELECTED") ?? 0)
    }

    // With made-up windows, on a single monitor
    Rectangle {
      id: capture

      readonly property string shownState: Quickshell.env("PREVIEW_SELECTED") ?? ""

      visible: root.view === "capture"
      width: 1600
      height: 900
      color: "#000000"

      CaptureSession {
        id: captureSession

        monitors: [{ name: "DP-1", x: 0, y: 0, width: 1600, height: 900 }]
        windows: [
          { x: 22, y: 54, width: 900, height: 824 },
          { x: 938, y: 54, width: 640, height: 824 }
        ]
        recording: capture.shownState === "recording"
        action: ["record", "recording"].includes(capture.shownState) ? "record" : "screenshot"
        target: ["window", "monitor", "screen"].includes(capture.shownState) ? capture.shownState : "region"
        dragStart: capture.shownState === "drag" ? { x: 300, y: 200 } : null
      }

      Repeater {
        model: captureSession.windows

        Rectangle {
          required property var modelData

          x: modelData.x
          y: modelData.y
          width: modelData.width
          height: modelData.height
          radius: 10
          color: "#4a5a78"
        }
      }

      RecordingIndicator {
        x: 1400
        y: 6
        since: Date.now() / 1000 - 3725
        foreground: "#e6e8ee"
        failedColor: "#ff6b6b"
      }

      CaptureOverlay {
        anchors.fill: parent
        session: captureSession
        originX: 0
        originY: 0
        showToolbar: true
        fontFamily: "JetBrainsMono Nerd Font"
        background: "#1e212a"
        foreground: "#e6e8ee"
        muted: "#8b91a3"
        accent: "#ff8cc6"
        failed: "#ff6b6b"
      }
    }

    Rectangle {
      id: mic

      visible: root.view === "mic"
      width: 240
      height: 32
      color: "#000000"

      Row {
        anchors.centerIn: parent
        spacing: 14

        Repeater {
          model: [false, true]

          MicIndicator {
            required property bool modelData

            audio: ({ muted: modelData })
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
          }
        }
      }
    }

    Rectangle {
      id: services

      visible: root.view === "services"
      width: 480
      height: 230
      color: "#000000"

      Rectangle {
        width: parent.width
        height: 32
        color: "#000000"

        Rectangle {
          anchors.bottom: parent.bottom
          width: parent.width
          height: 2
          color: "#ff8cc6"
        }

        ServiceIndicators {
          x: 12
          anchors.verticalCenter: parent.verticalCenter
          services: root.services
          foreground: "#e6e8ee"
          mutedColor: "#8b91a3"
          accent: "#ff8cc6"
          failedColor: "#ff6b6b"
        }
      }

      ServicePanel {
        x: 12
        y: 40
        services: root.services
        busy: ""
        background: "#1e212a"
        foreground: "#e6e8ee"
        mutedColor: "#8b91a3"
        accent: "#ff8cc6"
        failedColor: "#ff6b6b"
      }
    }

    Rectangle {
      id: usage

      readonly property var items: [
        { label: "CPU", usage: 7, temperature: 60, hot: 90 },
        { label: "GPU", usage: 100, temperature: 88, hot: 85 },
        { label: "RAM", usage: 48, full: 90 },
        { label: "/", usage: 93, full: 90 },
        { label: "Holiday <photos> 2026", usage: 57, full: 90 }
      ]

      visible: root.view === "usage"
      width: 640
      height: 96
      color: "#000000"

      Column {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Enough room, without temperatures, and too little room
        Repeater {
          model: [600, 540, 300]

          UsageText {
            required property int modelData

            items: usage.items
            availableWidth: modelData
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
            failedColor: "#ff6b6b"
          }
        }
      }
    }

    // The right half of the bar on a 1920 pixel wide monitor, connected and not, and
    // with the full addresses of wider monitors, which leave too little room here
    Rectangle {
      id: addresses

      visible: root.view === "addresses"
      width: 960
      height: 96
      color: "#000000"

      Repeater {
        model: [{ address: "192.0.2.10", compact: true }, { address: "", compact: true }, { address: "192.0.2.10", compact: false }]

        Item {
          id: half

          required property int index
          required property var modelData

          y: index * 32
          width: parent.width
          height: 32

          BarText {
            id: clockText
            x: -width / 2 // centered on the monitor
            anchors.verticalCenter: parent.verticalCenter
            color: "#e6e8ee"
            text: "Wed 30 Dec 26 22:58"
          }

          UsageText {
            anchors.right: controls.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            items: ["/", "/home", "/mnt/steam", "Backup"].map(name => ({ label: name, usage: 57, full: 90 }))
            availableWidth: controls.x - 14 - (clockText.x + clockText.width) - 14
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
            failedColor: "#ff6b6b"
          }

          Row {
            id: controls

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            Repeater {
              model: ["LAN", "TS"]

              AddressText {
                required property string modelData

                label: modelData
                address: half.modelData.address
                compact: half.modelData.compact
                foreground: "#e6e8ee"
                mutedColor: "#8b91a3"
                accent: "#ff8cc6"
              }
            }

            BarText {
              color: "#e6e8ee"
              text: "Vol 100%"
            }

            MicIndicator {
              anchors.verticalCenter: parent.verticalCenter
              audio: ({ muted: false })
              foreground: "#e6e8ee"
              mutedColor: "#8b91a3"
            }

            // In place of the tray
            Repeater {
              model: 5

              Rectangle {
                anchors.verticalCenter: parent?.verticalCenter
                width: 18
                height: 18
                radius: 4
                color: "#4a5a78"
              }
            }
          }
        }
      }
    }

    CpuPanel {
      id: cpu

      visible: root.view === "cpu"
      cpu: ({
        usage: 38,
        temperature: 73,
        cores: [[100, 4], [62, 31], [9, 0], [100, 100], [0, 0], [45, 12]].map(threads =>
          ({ usage: Math.round((threads[0] + threads[1]) / 2), threads: threads }))
      })
      hot: 90
      background: "#1e212a"
      foreground: "#e6e8ee"
      mutedColor: "#8b91a3"
      accent: "#ff8cc6"
      failedColor: "#ff6b6b"
    }

    Timer {
      interval: 300
      running: true
      onTriggered: {
        // Not earlier, as Qt first reports a pointer in the corner
        captureSession.pointer = { x: 1100, y: 640 };
        const item = { capture: capture, mic: mic, services: services, usage: usage, addresses: addresses, cpu: cpu }[root.view] ?? menu;
        item.grabToImage(result => {
          const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
          console.log(saved ? "Preview saved" : "Could not save the preview");
          Qt.quit();
        });
      }
    }
  }
}
