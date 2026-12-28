// Renders the power menu to an image, without showing a window. Used by
// scripts/preview-power-menu.sh; the bar doesn't load this file.
import Quickshell
import QtQuick

ShellRoot {
  FloatingWindow {
    implicitWidth: 960
    implicitHeight: 540

    PowerMenu {
      id: menu

      anchors.fill: parent
      fontFamily: "JetBrainsMono Nerd Font"
      background: "#1e212a"
      foreground: "#e6e8ee"
      muted: "#8b91a3"
      accent: "#33ccff"
      current: Number(Quickshell.env("PREVIEW_SELECTED") ?? 0)
    }

    Timer {
      interval: 300
      running: true
      onTriggered: menu.grabToImage(result => {
        const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
        console.log(saved ? "Preview saved" : "Could not save the preview");
        Qt.quit();
      })
    }
  }
}
