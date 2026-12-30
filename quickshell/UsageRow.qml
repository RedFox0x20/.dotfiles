// The texts of UsageText.qml, with or without normal temperatures. A separate file, as
// Quickshell failed to reload the bar with this as an inline component.
pragma ComponentBehavior: Bound

import QtQuick

Row {
  id: root

  required property var items // see SystemUsage.qml
  required property var format // a function of an item that returns its text

  signal clicked(label: string)

  spacing: 14

  Repeater {
    model: root.items.length // not the items, which would recreate the texts each time

    BarText {
      id: itemText

      required property int index

      textFormat: Text.StyledText
      text: root.format(root.items[index])

      TapHandler {
        onTapped: root.clicked(root.items[itemText.index].label)
      }
    }
  }
}
