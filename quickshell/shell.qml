// A simple top bar: workspaces, clock, volume and tray.
//
// Show or hide it with Super+B (hypr/hyprland.lua), or from a terminal:
//   qs ipc call bar toggle|open|close
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

ShellRoot {
  id: root

  // Look
  readonly property int barHeight: 32
  readonly property int fontSize: 14
  readonly property string fontFamily: "JetBrainsMono Nerd Font"
  readonly property color background: "#1e212a"
  readonly property color foreground: "#e6e8ee"
  readonly property color muted: "#8b91a3"
  readonly property color accent: "#33ccff"

  property bool barVisible: true

  IpcHandler {
    target: "bar"

    function toggle(): void { root.barVisible = !root.barVisible; }
    // Not "show", which qs takes as its own subcommand
    function open(): void { root.barVisible = true; }
    function close(): void { root.barVisible = false; }
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  readonly property PwNode sink: Pipewire.defaultAudioSink

  // Volume is only available for tracked devices
  PwObjectTracker {
    objects: [root.sink]
  }

  component BarText: Text {
    color: root.foreground
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
  }

  // One bar per monitor
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: bar

      required property var modelData

      screen: modelData
      visible: root.barVisible
      color: root.background
      implicitHeight: root.barHeight

      anchors {
        top: true
        left: true
        right: true
      }

      // Workspaces: click to switch
      Row {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
          model: Hyprland.workspaces

          Rectangle {
            id: workspace

            required property HyprlandWorkspace modelData

            // Special workspaces (the scratchpad) have negative IDs
            visible: modelData.id > 0 && modelData.monitor?.name === bar.screen?.name
            width: 24
            height: 22
            radius: 6
            color: modelData.active ? root.accent : "transparent"

            BarText {
              anchors.centerIn: parent
              text: workspace.modelData.name
              color: workspace.modelData.active ? root.background : root.muted
            }

            MouseArea {
              anchors.fill: parent
              onClicked: workspace.modelData.activate()
            }
          }
        }
      }

      // Clock
      BarText {
        anchors.centerIn: parent
        text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
      }

      Row {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        // Volume: scroll to change, click to mute
        BarText {
          id: volume

          readonly property PwNodeAudio audio: root.sink?.audio ?? null

          anchors.verticalCenter: parent.verticalCenter
          visible: audio !== null
          color: audio?.muted ? root.muted : root.foreground
          text: audio?.muted ? "Muted" : `Vol ${Math.round((audio?.volume ?? 0) * 100)}%`

          MouseArea {
            anchors.fill: parent
            onClicked: volume.audio.muted = !volume.audio.muted
            onWheel: event => {
              const step = event.angleDelta.y > 0 ? 0.05 : -0.05;
              volume.audio.volume = Math.max(0, Math.min(1, volume.audio.volume + step));
            }
          }
        }

        // Tray: left click opens the app, right click opens its menu
        Repeater {
          model: SystemTray.items

          IconImage {
            id: trayItem

            required property SystemTrayItem modelData

            anchors.verticalCenter: parent?.verticalCenter
            implicitSize: 18
            source: modelData.icon

            QsMenuAnchor {
              id: menu
              menu: trayItem.modelData.menu
              anchor.item: trayItem
              anchor.edges: Edges.Bottom
              anchor.gravity: Edges.Bottom
            }

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              onClicked: event => {
                if (event.button === Qt.RightButton || trayItem.modelData.onlyMenu) {
                  if (trayItem.modelData.hasMenu) menu.open();
                } else {
                  trayItem.modelData.activate();
                }
              }
            }
          }
        }
      }
    }
  }
}
