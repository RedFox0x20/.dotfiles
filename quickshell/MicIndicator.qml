// Whether the microphone is on, for the bar. Click to mute.
import QtQuick

BarText {
  id: mic

  // The microphone's PwNodeAudio, or null without a microphone
  required property var audio
  required property color foreground
  required property color mutedColor

  visible: audio !== null
  color: audio?.muted ? mutedColor : foreground
  text: audio?.muted ? "Mic muted" : "Mic on"

  MouseArea {
    anchors.fill: parent
    onClicked: mic.audio.muted = !mic.audio.muted
  }
}
