// What is captured, as far as it is on one monitor: outlined with a countdown before the
// capture, or lit up by a flash after it. CaptureAreaWindow.qml puts it in a window that lets
// clicks through; preview.qml renders it to an image.
import QtQuick

Item {
  id: root

  required property var area // { x, y, width, height } on the whole desktop, or null
  // The position of this monitor on the whole desktop
  required property real originX
  required property real originY
  required property color background
  required property color foreground
  required property color accent
  property int seconds: 0 // or 0 for the flash

  readonly property real areaLeft: area ? Math.max(0, area.x - originX) : 0
  readonly property real areaTop: area ? Math.max(0, area.y - originY) : 0
  readonly property real areaRight: area ? Math.min(width, area.x + area.width - originX) : 0
  readonly property real areaBottom: area ? Math.min(height, area.y + area.height - originY) : 0

  onSecondsChanged: if (seconds > 0) beat.restart()
  onAreaChanged: if (seconds === 0) fade.restart()

  Item {
    visible: width > 0 && height > 0
    x: root.areaLeft
    y: root.areaTop
    width: root.areaRight - root.areaLeft
    height: root.areaBottom - root.areaTop

    Rectangle {
      id: flash

      anchors.fill: parent
      visible: root.seconds === 0
      color: "#ffffff"
      opacity: 0

      NumberAnimation on opacity {
        id: fade
        from: 0.7
        to: 0
        duration: 450
        easing.type: Easing.InOutQuad
      }
    }

    Rectangle {
      anchors.fill: parent
      visible: root.seconds > 0
      color: "transparent"
      border.width: 2
      border.color: root.accent
    }

    Rectangle {
      anchors.centerIn: parent
      visible: root.seconds > 0
      width: Math.max(48, Math.min(160, parent.width * 0.6, parent.height * 0.6))
      height: width
      radius: width / 2
      color: Qt.alpha(root.background, 0.85)
      border.width: 3
      border.color: root.accent

      BarText {
        id: number

        anchors.centerIn: parent
        text: root.seconds
        color: root.foreground
        font.pixelSize: Math.round(parent.width * 0.5)
        font.weight: Font.DemiBold

        NumberAnimation on scale {
          id: beat
          from: 1.3
          to: 1
          duration: 250
          easing.type: Easing.OutCubic
        }
      }
    }
  }
}
