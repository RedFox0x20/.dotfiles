// The screenshot and recording interface on one monitor: darkens what is not selected,
// and shows the toolbar. Capture.qml puts it in a window; preview.qml renders it to an
// image.
//
// Left and Right choose what to capture, Tab switches between screenshot and
// recording, D changes the delay, Enter captures what is highlighted, and Escape closes.
pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  required property CaptureSession session
  // The position of this monitor on the whole desktop
  required property real originX
  required property real originY
  // Only on the monitor where the interface was opened
  required property bool showToolbar

  required property string fontFamily // with the icons
  required property color background
  required property color foreground
  required property color muted
  required property color accent
  required property color failed

  readonly property color shade: "#99101218"
  readonly property bool selected: session.selection !== null
  // The selection on this monitor, or an empty area at the corner
  readonly property real holeLeft: selected ? clampX(session.selection.x) : 0
  readonly property real holeTop: selected ? clampY(session.selection.y) : 0
  readonly property real holeRight: selected ? clampX(session.selection.x + session.selection.width) : 0
  readonly property real holeBottom: selected ? clampY(session.selection.y + session.selection.height) : 0
  readonly property bool holeVisible: holeRight > holeLeft && holeBottom > holeTop

  function clampX(x: real): real { return Math.max(0, Math.min(width, x - originX)); }
  function clampY(y: real): real { return Math.max(0, Math.min(height, y - originY)); }

  focus: true

  Keys.onPressed: event => {
    switch (event.key) {
    case Qt.Key_Escape:
      root.session.closed();
      break;
    case Qt.Key_Left:
      root.session.moveTarget(-1);
      break;
    case Qt.Key_Right:
      root.session.moveTarget(1);
      break;
    case Qt.Key_Tab:
    case Qt.Key_Backtab:
      root.session.action = root.session.action === "record" ? "screenshot" : "record";
      break;
    case Qt.Key_D:
      if (root.session.canSelect && !event.isAutoRepeat) root.session.nextDelay();
      break;
    case Qt.Key_Return:
    case Qt.Key_Enter:
      if (!event.isAutoRepeat) root.session.confirm();
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  // Everything around the selection. Without one, the last covers the whole monitor.
  Rectangle {
    visible: root.holeVisible
    width: root.width
    height: root.holeTop
    color: root.shade
  }
  Rectangle {
    visible: root.holeVisible
    y: root.holeTop
    width: root.holeLeft
    height: root.holeBottom - root.holeTop
    color: root.shade
  }
  Rectangle {
    visible: root.holeVisible
    x: root.holeRight
    y: root.holeTop
    width: root.width - root.holeRight
    height: root.holeBottom - root.holeTop
    color: root.shade
  }
  Rectangle {
    y: root.holeVisible ? root.holeBottom : 0
    width: root.width
    height: root.height - y
    color: root.shade
  }

  Rectangle {
    visible: root.holeVisible
    x: root.holeLeft
    y: root.holeTop
    width: root.holeRight - root.holeLeft
    height: root.holeBottom - root.holeTop
    color: "transparent"
    border.width: 2
    border.color: root.accent

    // The size, and the name of a desktop
    Rectangle {
      visible: parent.width > width + 16 && parent.height > height + 16
      x: 8
      y: 8
      width: size.width + 16
      height: size.height + 8
      radius: 6
      color: root.background

      BarText {
        id: size
        anchors.centerIn: parent
        color: root.foreground
        text: {
          const area = root.session.selection;
          if (!area) return "";
          const name = root.session.target === "monitor" ? `${area.name}  ` : "";
          return `${name}${area.width} × ${area.height}`;
        }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: !root.session.canSelect ? Qt.ArrowCursor
      : root.session.target === "region" ? Qt.CrossCursor : Qt.PointingHandCursor
    // While the button is down, this also gets positions on other monitors
    onPressed: event => root.session.press(event.x + root.originX, event.y + root.originY)
    onPositionChanged: event => root.session.move(event.x + root.originX, event.y + root.originY)
    onReleased: event => {
      if (root.session.canSelect) root.session.release(event.x + root.originX, event.y + root.originY);
    }
    onCanceled: root.session.dragStart = null
  }

  component ToolButton: Rectangle {
    id: button

    property string icon
    property string label
    property bool checked: false
    property color iconColor: contentColor
    readonly property color contentColor: checked ? root.background : root.foreground

    signal clicked

    width: content.width + 24
    height: 40
    radius: 8
    color: checked ? root.accent : Qt.lighter(root.background, pointer.containsMouse ? 1.7 : 1.3)

    Row {
      id: content

      anchors.centerIn: parent
      spacing: 8

      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: button.icon !== ""
        text: button.icon
        color: button.iconColor
        font.family: root.fontFamily
        font.pixelSize: 20
      }

      BarText {
        anchors.verticalCenter: parent.verticalCenter
        visible: button.label !== ""
        text: button.label
        color: button.contentColor
      }
    }

    MouseArea {
      id: pointer
      anchors.fill: parent
      hoverEnabled: true
      onClicked: button.clicked()
    }
  }

  component Separator: Rectangle {
    width: 1
    height: 40
    color: Qt.lighter(root.background, 1.9)
  }

  Rectangle {
    id: toolbar

    // Out of the way while selecting an area
    visible: root.showToolbar && root.session.dragStart === null
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 48
    width: tools.width + 24
    height: tools.height + 24
    radius: 14
    color: root.background
    border.width: 1
    border.color: Qt.lighter(root.background, 1.9)

    // Clicks between the buttons must not select what is behind the toolbar
    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
    }

    Column {
      id: tools

      anchors.centerIn: parent
      spacing: 8

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8

        // Icons are from the Material Design set in Nerd Fonts
        ToolButton {
          icon: "\u{f0100}"
          label: "Screenshot"
          checked: root.session.action === "screenshot"
          onClicked: root.session.action = "screenshot"
        }
        ToolButton {
          icon: "\u{f044a}"
          iconColor: root.session.recording && !checked ? root.failed : contentColor
          label: "Record"
          checked: root.session.action === "record"
          onClicked: root.session.action = "record"
        }

        Separator {}

        Repeater {
          model: root.session.canSelect ? root.session.targets : []

          ToolButton {
            required property var modelData

            icon: modelData.icon
            label: modelData.label
            checked: root.session.target === modelData.id
            onClicked: root.session.chooseTarget(modelData.id)
          }
        }

        ToolButton {
          visible: !root.session.canSelect
          icon: "\u{f04db}"
          iconColor: root.failed
          label: "Stop recording"
          onClicked: root.session.stop()
        }

        Separator {
          visible: delay.visible
        }

        ToolButton {
          id: delay
          visible: root.session.canSelect
          icon: "\u{f051b}"
          label: root.session.delay > 0 ? `${root.session.delay} s delay` : "No delay"
          onClicked: root.session.nextDelay()
        }

        ToolButton {
          id: sound
          visible: root.session.action === "record" && root.session.canSelect
          icon: root.session.sound ? "\u{f057e}" : "\u{f0581}"
          label: root.session.sound ? "Sound on" : "Sound off"
          onClicked: root.session.sound = !root.session.sound
        }
        ToolButton {
          visible: sound.visible
          icon: root.session.microphone ? "\u{f036c}" : "\u{f036d}"
          label: root.session.microphone ? "Mic on" : "Mic off"
          onClicked: root.session.microphone = !root.session.microphone
        }

        Separator {}

        ToolButton {
          icon: "\u{f0156}"
          onClicked: root.session.closed()
        }
      }

      BarText {
        anchors.horizontalCenter: parent.horizontalCenter
        color: root.muted
        text: root.session.canSelect
          ? root.session.targets.find(target => target.id === root.session.target)?.hint ?? ""
          : "A recording is running"
      }
    }
  }
}
