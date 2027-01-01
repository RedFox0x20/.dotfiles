// A network address in the bar, or only "LAN IP" when compact. Click to copy the address,
// without the label; the text lights up briefly to confirm. With a panel, a click opens that.
import Quickshell
import QtQuick

BarText {
  id: root

  required property string label
  required property string address // empty when not connected
  property bool compact: false // leaves out the address to save room
  property bool hasPanel: false // clicks are for the panel, also when not connected
  required property color foreground
  required property color mutedColor
  required property color accent

  signal clicked

  color: copied.running ? accent : address ? foreground : mutedColor
  text: `${label} ${!address ? "off" : compact ? "IP" : address}`

  Timer {
    id: copied
    interval: 600
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.hasPanel || root.address !== ""
    onClicked: {
      root.clicked();
      if (root.hasPanel) return;
      Quickshell.execDetached(["wl-copy", "--", root.address]);
      copied.restart();
    }
  }
}
