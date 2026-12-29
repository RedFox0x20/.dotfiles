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
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 14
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
          fontFamily: "JetBrainsMono Nerd Font"
          fontSize: 14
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
        fontFamily: "JetBrainsMono Nerd Font"
        fontSize: 14
        background: "#1e212a"
        foreground: "#e6e8ee"
        mutedColor: "#8b91a3"
        accent: "#ff8cc6"
        failedColor: "#ff6b6b"
      }
    }

    Timer {
      interval: 300
      running: true
      onTriggered: ({ mic: mic, services: services }[root.view] ?? menu).grabToImage(result => {
        const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
        console.log(saved ? "Preview saved" : "Could not save the preview");
        Qt.quit();
      })
    }
  }
}
