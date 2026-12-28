// The power menu: Lock, Sleep, Logout, Reboot and Shutdown. shell.qml puts it in a
// window; preview.qml renders it to an image.
//
// Arrow keys or Tab to choose, Enter to run, Escape or a click outside to close.
pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
  id: root

  required property string fontFamily
  required property color background
  required property color foreground
  required property color muted
  required property color accent

  property int current: 0

  signal closed
  signal chosen(command: list<string>)

  // Icons are from the Material Design set in Nerd Fonts
  readonly property var actions: [
    { label: "Lock", icon: "\u{f033e}", command: ["loginctl", "lock-session"] },
    // hypridle locks the screen before sleep
    { label: "Sleep", icon: "\u{f0904}", command: ["systemctl", "suspend"] },
    { label: "Logout", icon: "\u{f0343}", command: ["uwsm", "stop"] },
    { label: "Reboot", icon: "\u{f0709}", command: ["systemctl", "reboot"] },
    { label: "Shutdown", icon: "\u{f0425}", command: ["systemctl", "poweroff"] }
  ]

  function move(step: int): void {
    root.current = (root.current + step + root.actions.length) % root.actions.length;
  }

  color: "#99101218"
  focus: true

  Keys.onPressed: event => {
    switch (event.key) {
    case Qt.Key_Escape:
      root.closed();
      break;
    case Qt.Key_Left:
    case Qt.Key_Up:
    case Qt.Key_Backtab:
      root.move(-1);
      break;
    case Qt.Key_Right:
    case Qt.Key_Down:
    case Qt.Key_Tab:
      root.move(1);
      break;
    case Qt.Key_Return:
    case Qt.Key_Enter:
      // A held key must not run the action
      if (!event.isAutoRepeat) root.chosen(root.actions[root.current].command);
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.closed()
  }

  Rectangle {
    anchors.centerIn: parent
    width: buttons.width + 32
    height: buttons.height + 32
    radius: 14
    color: root.background

    // Clicks between the buttons must not close the menu
    MouseArea {
      anchors.fill: parent
    }

    Row {
      id: buttons

      anchors.centerIn: parent
      spacing: 12

      Repeater {
        model: root.actions

        Rectangle {
          id: button

          required property var modelData
          required property int index
          readonly property bool selected: root.current === index

          width: 128
          height: 128
          radius: 10
          color: selected ? root.accent : Qt.lighter(root.background, 1.3)

          Column {
            anchors.centerIn: parent
            spacing: 10

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: button.modelData.icon
              color: button.selected ? root.background : root.foreground
              font.family: root.fontFamily
              font.pixelSize: 44
            }

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: button.modelData.label
              color: button.selected ? root.background : root.muted
              font.family: root.fontFamily
              font.pixelSize: 15
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            // Not onEntered, which also fires when the menu opens under a
            // resting pointer and would change the selection
            onPositionChanged: root.current = button.index
            onClicked: root.chosen(button.modelData.command)
          }
        }
      }
    }
  }
}
