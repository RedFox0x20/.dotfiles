// The seconds until a delayed screenshot or recording, for the bar. Click to cancel.
import QtQuick

BarText {
  id: root

  required property int seconds // or 0 when nothing is waiting
  required property bool record // rather than a screenshot

  signal clicked

  visible: seconds > 0
  text: `${record ? "Recording" : "Screenshot"} in ${seconds}`

  TapHandler {
    onTapped: root.clicked()
  }
}
