// Shows CaptureArea.qml over everything on a monitor, but out of the way of the pointer
// and keyboard.
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
  id: root

  required property ShellScreen modelData
  required property var area
  required property color background
  required property color foreground
  required property color accent
  property int seconds: 0

  screen: modelData
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore // cover the bar too
  mask: Region {} // clicks go through
  WlrLayershell.namespace: "capture" // has no animation, see hypr/hyprland.lua
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  CaptureArea {
    anchors.fill: parent
    area: root.area
    originX: root.modelData.x
    originY: root.modelData.y
    background: root.background
    foreground: root.foreground
    accent: root.accent
    seconds: root.seconds
  }
}
