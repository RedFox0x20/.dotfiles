// A slider in the control panel, from 0 to 1: drag, click or scroll. Clicking the icon
// or the name does something of its own.
import QtQuick

Item {
  id: root

  required property var theme // the colors and icon font of shell.qml
  required property string icon
  required property string name
  required property real value
  property bool muted: false
  property bool canUnfold: false
  property bool unfolded: false

  readonly property alias dragging: area.pressed

  signal moved(value: real)
  signal iconClicked
  signal nameClicked

  // Follows the pointer while dragging, as the real value can lag behind
  property real dragValue: 0
  readonly property real shownValue: dragging ? dragValue : Math.max(0, Math.min(1, value))

  implicitHeight: 48

  Text {
    id: iconText
    x: 14
    width: 24
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignHCenter
    text: root.icon
    color: root.muted ? root.theme.muted : root.theme.foreground
    font.family: root.theme.fontFamily
    font.pixelSize: 22

    MouseArea {
      anchors.fill: parent
      anchors.margins: -8 // easier to hit
      onClicked: root.iconClicked()
    }
  }

  BarText {
    id: nameText
    anchors.left: track.left
    y: 4
    width: Math.min(implicitWidth, valueText.x - x - 30)
    elide: Text.ElideRight
    text: root.name
    textFormat: Text.PlainText
    color: nameHover.hovered && root.canUnfold ? root.theme.foreground : root.theme.muted
    font.pixelSize: 13

    HoverHandler {
      id: nameHover
    }

    MouseArea {
      anchors.fill: parent
      anchors.rightMargin: -20 // the chevron
      onClicked: root.nameClicked()
    }
  }

  Text {
    visible: root.canUnfold
    anchors.left: nameText.right
    anchors.leftMargin: 4
    anchors.verticalCenter: nameText.verticalCenter
    text: root.unfolded ? "\u{f0143}" : "\u{f0140}" // chevron up or down
    color: nameText.color
    font.family: root.theme.fontFamily
    font.pixelSize: 14
  }

  BarText {
    id: valueText
    anchors.right: track.right
    y: 4
    text: root.muted ? "Muted" : `${Math.round(root.shownValue * 100)}%`
    color: root.muted ? root.theme.muted : root.theme.foreground
    font.pixelSize: 13
  }

  Rectangle {
    id: track
    anchors.left: iconText.right
    anchors.leftMargin: 14
    anchors.right: parent.right
    anchors.rightMargin: 14
    y: 30
    height: 6
    radius: 3
    color: Qt.lighter(root.theme.background, 2)

    Rectangle {
      width: parent.width * root.shownValue
      height: parent.height
      radius: parent.radius
      color: root.muted ? root.theme.muted : root.theme.accent
    }

    Rectangle {
      x: (parent.width - width) * root.shownValue
      anchors.verticalCenter: parent.verticalCenter
      width: 14
      height: 14
      radius: 7
      color: root.theme.foreground
    }

    MouseArea {
      id: area

      function move(x: real): void {
        // Around the middle of the knob
        root.dragValue = Math.max(0, Math.min(1, (x + anchors.leftMargin - 7) / (track.width - 14)));
        root.moved(root.dragValue);
      }

      anchors.fill: parent
      anchors.leftMargin: -7
      anchors.rightMargin: -7
      anchors.topMargin: -8
      anchors.bottomMargin: -8
      preventStealing: true // the panel can scroll
      onPressed: event => move(event.x)
      onPositionChanged: event => move(event.x)
      onWheel: event => {
        // As for the volume in shell.qml
        if (event.angleDelta.y === 0) return;
        root.moved(Math.max(0, Math.min(1, root.shownValue + 0.05 * event.angleDelta.y / 120)));
      }
    }
  }
}
