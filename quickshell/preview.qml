// Renders the power menu or the microphone indicator to an image, without
// showing a window. Used by scripts/preview.sh; the bar doesn't load this file.
import Quickshell
import QtQuick

ShellRoot {
  id: root

  readonly property bool showMic: Quickshell.env("PREVIEW_VIEW") === "mic"

  FloatingWindow {
    implicitWidth: 960
    implicitHeight: 540

    PowerMenu {
      id: menu

      visible: !root.showMic
      anchors.fill: parent
      fontFamily: "JetBrainsMono Nerd Font"
      background: "#1e212a"
      foreground: "#e6e8ee"
      muted: "#8b91a3"
      accent: "#33ccff"
      current: Number(Quickshell.env("PREVIEW_SELECTED") ?? 0)
    }

    Rectangle {
      id: mic

      visible: root.showMic
      width: 240
      height: 32
      color: "#1e212a"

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

    Timer {
      interval: 300
      running: true
      onTriggered: (root.showMic ? mic : menu).grabToImage(result => {
        const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
        console.log(saved ? "Preview saved" : "Could not save the preview");
        Qt.quit();
      })
    }
  }
}
