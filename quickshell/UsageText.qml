// Usage and temperatures in the bar, such as "CPU 12% 60°" and "RAM 12.9/31 GB". Leaves
// out normal temperatures, decimals and units when there isn't enough room.
import QtQuick

Item {
  id: root

  required property var items // see SystemUsage.qml
  required property real availableWidth
  required property color foreground
  required property color mutedColor
  required property color failedColor

  readonly property bool fits: full.implicitWidth <= availableWidth

  visible: items.length > 0 && availableWidth > 0
  implicitWidth: Math.min(fits ? full.implicitWidth : compact.implicitWidth, Math.max(0, availableWidth))
  readonly property real firstWidth: Math.min((fits ? full : compact).firstWidth, width)
  implicitHeight: full.implicitHeight
  clip: true

  function colored(text: string, color: color): string {
    return `<font color="${color}">${text}</font>`;
  }

  function escaped(text: string): string {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  // Used and total memory, such as "12.9/31 GB", or "13/31" when short
  function amount(item: var, short: bool): string {
    const gigabyte = 1024 ** 3; // as memory is sold
    const total = Math.round(item.total / gigabyte);
    return short ? `${Math.round(item.used / gigabyte)}/${total}` : `${(item.used / gigabyte).toFixed(1)}/${total} GB`;
  }

  function format(item: var, short: bool): string {
    if (!item) return ""; // about to be removed
    const name = item.label.length > 14 ? `${item.label.slice(0, 13)}…` : item.label;
    // An invisible digit, so that the text doesn't shift between 9% and 10%
    const value = item.total ? amount(item, short) : `${item.usage}%`;
    const padding = parseFloat(value) < 10 ? `<font color="#00000000">0</font>` : "";
    const parts = [
      colored(escaped(name), mutedColor),
      padding + colored(value.replace(" ", "&nbsp;"), item.usage >= item.full ? failedColor : foreground)
    ];
    const hot = item.temperature >= item.hot;
    if (typeof item.temperature === "number" && (!short || hot))
      parts.push(colored(`${item.temperature}°`, hot ? failedColor : foreground));
    return parts.join("&nbsp;");
  }

  UsageRow {
    id: full
    visible: root.fits
    items: root.items
    format: item => root.format(item, false)
  }

  UsageRow {
    id: compact
    visible: !root.fits
    items: root.items
    format: item => root.format(item, true)
  }
}
