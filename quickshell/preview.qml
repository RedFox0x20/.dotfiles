// Renders the power menu or part of the bar to an image, without showing a window. Used by scripts/preview.sh; the bar doesn't load this file.
import Quickshell
import QtQuick

ShellRoot {
  id: root

  readonly property string view: Quickshell.env("PREVIEW_VIEW") ?? "power-menu"
  readonly property var services: [
    { id: "ssh", label: "SSH", name: "SSH server", state: "inactive" },
    { id: "vnc", label: "VNC", name: "VNC server", state: "failed" },
    { id: "ssh-agent", label: "SSH agent", name: "SSH agent", state: "active", provider: "OpenSSH" },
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
        { label: "/", usage: 93, temperature: 40, full: 90, hot: 75 },
        { label: "Holiday <photos> 2026", usage: 57, full: 90, hot: 75 }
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
          model: [600, 480, 300]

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

    Timer {
      interval: 300
      running: true
      onTriggered: ({ mic: mic, services: services, usage: usage }[root.view] ?? menu).grabToImage(result => {
        const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
        console.log(saved ? "Preview saved" : "Could not save the preview");
        Qt.quit();
      })
    }
  }
}
