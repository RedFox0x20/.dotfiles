// A dot and the length of the running recording, for the bar. Click to stop.
import QtQuick

Row {
  id: root

  required property real since // in seconds since 1970, or 0 when not recording
  required property color foreground
  required property color failedColor

  property real now: Date.now() / 1000
  readonly property int elapsed: Math.max(0, Math.floor(now - since))

  signal clicked

  function format(seconds: int): string {
    const pad = value => String(value).padStart(2, "0");
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor(seconds / 60) % 60;
    return hours > 0 ? `${hours}:${pad(minutes)}:${pad(seconds % 60)}` : `${minutes}:${pad(seconds % 60)}`;
  }

  visible: since > 0
  spacing: 6

  Timer {
    interval: 1000
    running: root.since > 0
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = Date.now() / 1000
  }

  Rectangle {
    anchors.verticalCenter: parent.verticalCenter
    width: 10
    height: 10
    radius: 5
    color: root.failedColor
  }

  BarText {
    text: `Rec ${root.format(root.elapsed)}`
    color: root.foreground
  }

  TapHandler {
    onTapped: root.clicked()
  }
}
