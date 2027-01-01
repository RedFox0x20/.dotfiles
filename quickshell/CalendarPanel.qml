// A month at a time, with today highlighted. Scroll or use the arrows to change the month,
// and click its name to go back to today. shell.qml puts it in a popup; preview.qml
// renders it to an image.
pragma ComponentBehavior: Bound

import QtQuick

Rectangle {
  id: root

  required property date today
  required property var theme // the colors and icon font of shell.qml
  property int offset: 0 // months from the current one

  readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)
  readonly property int firstWeekday: Qt.locale().firstDayOfWeek % 7 // 0 is Sunday
  readonly property int leadingDays: (month.getDay() - firstWeekday + 7) % 7
  readonly property int cellWidth: 40
  readonly property int cellHeight: 32

  implicitWidth: 7 * cellWidth + 24
  implicitHeight: rows.height + 24
  radius: 10
  color: theme.background
  border.width: 1
  border.color: Qt.lighter(theme.background, 1.8)

  component HeaderButton: Rectangle {
    id: button

    property alias label: label

    signal clicked

    height: 32
    radius: 6
    color: buttonHover.hovered ? Qt.lighter(root.theme.background, 1.6) : "transparent"

    BarText {
      id: label
      anchors.centerIn: parent
      color: root.theme.foreground
    }

    HoverHandler {
      id: buttonHover
    }

    MouseArea {
      anchors.fill: parent
      onClicked: button.clicked()
    }
  }

  WheelHandler {
    property real turned: 0

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
      // One notch of a normal wheel is 120; touchpads and high-resolution wheels
      // send smaller amounts
      turned += event.angleDelta.y;
      const steps = Math.trunc(turned / 120);
      turned -= steps * 120;
      root.offset -= steps;
    }
  }

  Column {
    id: rows

    anchors.centerIn: parent
    width: 7 * root.cellWidth
    spacing: 4

    Row {
      HeaderButton {
        width: root.cellWidth
        label.text: "\u{f0141}"
        label.font.family: root.theme.fontFamily
        label.font.pixelSize: 20
        onClicked: root.offset--
      }

      HeaderButton {
        width: 5 * root.cellWidth
        label.text: Qt.formatDate(root.month, "MMMM yyyy")
        label.font.weight: Font.DemiBold
        onClicked: root.offset = 0
      }

      HeaderButton {
        width: root.cellWidth
        label.text: "\u{f0142}"
        label.font.family: root.theme.fontFamily
        label.font.pixelSize: 20
        onClicked: root.offset++
      }
    }

    Row {
      Repeater {
        model: 7

        BarText {
          required property int index

          width: root.cellWidth
          horizontalAlignment: Text.AlignHCenter
          text: Qt.locale().standaloneDayName((root.firstWeekday + index) % 7, Locale.ShortFormat)
          color: root.theme.muted
          font.pixelSize: 13
        }
      }
    }

    Grid {
      columns: 7

      Repeater {
        model: 42 // always six weeks, so that the height stays the same

        Item {
          id: cell

          required property int index
          readonly property date day: new Date(root.month.getFullYear(), root.month.getMonth(), 1 - root.leadingDays + index)
          readonly property bool inMonth: day.getMonth() === root.month.getMonth()
          readonly property bool isToday: day.toDateString() === root.today.toDateString()

          width: root.cellWidth
          height: root.cellHeight

          Rectangle {
            anchors.centerIn: parent
            visible: cell.isToday
            width: 32
            height: 28
            radius: 6
            color: root.theme.accent
            opacity: cell.inMonth ? 1 : 0.5
          }

          BarText {
            anchors.centerIn: parent
            text: cell.day.getDate()
            color: cell.isToday ? root.theme.background : cell.inMonth ? root.theme.foreground : root.theme.muted
            opacity: cell.inMonth || cell.isToday ? 1 : 0.5
          }
        }
      }
    }
  }
}
