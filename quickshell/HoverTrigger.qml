// The area of the bar that opens a panel when the pointer rests on it, or with a click.
import Quickshell
import QtQuick

Item {
  id: root

  required property HoverPanel panel
  required property ShellScreen screen

  HoverHandler {
    onHoveredChanged: {
      root.panel.triggerHovered = hovered;
      if (hovered) openTimer.restart();
      else openTimer.stop();
    }
  }

  // Not when the pointer only passes by
  Timer {
    id: openTimer
    interval: 120
    onTriggered: root.panel.screen = root.screen
  }

  TapHandler {
    onTapped: root.panel.screen = root.screen
  }
}
