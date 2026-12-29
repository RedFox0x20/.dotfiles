// A network address in the bar. Click to copy it, without the label; it lights
// up briefly to confirm.
import Quickshell
import QtQuick

BarText {
  id: root

  required property string label
  required property string address // empty when not connected
  required property color foreground
  required property color mutedColor
  required property color accent

  color: copied.running ? accent : address ? foreground : mutedColor
  text: `${label} ${address || "off"}`

  Timer {
    id: copied
    interval: 600
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.address !== ""
    onClicked: {
      Quickshell.execDetached(["wl-copy", "--", root.address]);
      copied.restart();
    }
  }
}
