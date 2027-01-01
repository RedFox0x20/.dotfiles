// Where a panel that opens under the pointer is open. It closes when the pointer has left
// both the panel and what opens it (HoverTrigger.qml).
import Quickshell
import QtQuick

Scope {
  id: root

  property ShellScreen screen: null // where it is open, or null
  property bool triggerHovered: false
  property bool panelHeld: false // set by the panel, while it is hovered or in use
  readonly property bool held: triggerHovered || panelHeld

  onHeldChanged: {
    if (held) closeTimer.stop();
    else closeTimer.restart();
  }
  onScreenChanged: closeTimer.stop() // left over from the last time

  // Time to move from the trigger to the panel, or back after slipping off
  Timer {
    id: closeTimer
    interval: 400
    onTriggered: root.screen = null
  }
}
