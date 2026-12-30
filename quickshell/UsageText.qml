// Usage and temperatures in the bar, such as "CPU 12% 60°". Leaves out normal
// temperatures when there isn't enough room.
pragma ComponentBehavior: Bound

import QtQuick

Item {
  id: root

  required property var items // see SystemUsage.qml
  required property real availableWidth
  required property color foreground
  required property color mutedColor
  required property color failedColor

  signal clicked(label: string)

  readonly property bool fits: full.implicitWidth <= availableWidth

  visible: items.length > 0 && availableWidth > 0
  implicitWidth: Math.min(fits ? full.implicitWidth : compact.implicitWidth, Math.max(0, availableWidth))
  implicitHeight: full.implicitHeight
  clip: true

  function colored(text: string, color: color): string {
    return `<font color="${color}">${text}</font>`;
  }

  function escaped(text: string): string {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  function format(item: var, temperatures: bool): string {
    if (!item) return ""; // about to be removed
    const name = item.label.length > 14 ? `${item.label.slice(0, 13)}…` : item.label;
    // An invisible digit, so that the text doesn't shift between 9% and 10%
    const padding = item.usage < 10 ? `<font color="#00000000">0</font>` : "";
    const parts = [
      colored(escaped(name), mutedColor),
      padding + colored(`${item.usage}%`, item.usage >= item.full ? failedColor : foreground)
    ];
    const hot = item.temperature >= item.hot;
    if (typeof item.temperature === "number" && (temperatures || hot))
      parts.push(colored(`${item.temperature}°`, hot ? failedColor : foreground));
    return parts.join("&nbsp;");
  }

  component Items: Row {
    id: row

    required property bool temperatures

    spacing: 14

    Repeater {
      model: root.items.length // not the items, which would recreate the texts each time

      BarText {
        id: itemText

        required property int index

        textFormat: Text.StyledText
        text: root.format(root.items[index], row.temperatures)

        TapHandler {
          onTapped: root.clicked(root.items[itemText.index].label)
        }
      }
    }
  }

  Items {
    id: full
    visible: root.fits
    temperatures: true
  }

  Items {
    id: compact
    visible: !root.fits
    temperatures: false
  }
}
