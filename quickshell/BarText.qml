// Text in the bar and its panels. Inter is installed by home/red/desktop.nix.
import QtQuick

Text {
  font.family: "Inter"
  font.pixelSize: 16
  font.weight: Font.Medium
  // Digits of equal width, so that the clock and volume don't shift
  font.features: ({ tnum: 1 })
}
