// Text in the bar and its panels. Inter is installed by modules/home/quickshell.nix.
import QtQuick

Text {
  font.family: "Inter"
  font.pixelSize: 16
  font.weight: Font.Medium
  // Digits of equal width, so that the clock and volume don't shift
  font.features: ({ tnum: 1 })
}
