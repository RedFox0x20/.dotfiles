// How busy the processor, graphics card, memory of both and drives are, and how warm
// the first two are. Measured by system-usage.py.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  // Off while nothing shows the information
  property bool active: true

  property var usage: ({})

  // For CpuPanel.qml
  readonly property var cpu: usage.cpu
  readonly property real cpuHot: 90

  // For UsageText.qml. The limits are where the text turns red.
  readonly property var system: [
    { label: "CPU", usage: usage.cpu?.usage, temperature: usage.cpu?.temperature, hot: cpuHot },
    { label: "GPU", usage: usage.gpu?.usage, temperature: usage.gpu?.temperature, hot: 85 },
    { label: "RAM", usage: usage.memory?.usage, used: usage.memory?.used, total: usage.memory?.total, full: 90 },
    { label: "VRAM", usage: usage.gpu?.memory?.usage, used: usage.gpu?.memory?.used, total: usage.gpu?.memory?.total, full: 90 }
  ].filter(item => typeof item.usage === "number")

  // For ControlPanel.qml
  readonly property var storage: usage.drives ?? []

  readonly property var drives: (usage.drives ?? []).map(drive =>
    ({ label: drive.name, usage: drive.usage, full: 90 }))

  onActiveChanged: monitor.running = active

  Process {
    id: monitor
    running: true
    command: ["python3", Quickshell.shellPath("system-usage.py")]
    stdout: SplitParser {
      onRead: line => {
        try {
          root.usage = JSON.parse(line);
        } catch (error) {
          console.warn("Unexpected output of system-usage.py:", line);
        }
      }
    }
    onExited: {
      root.usage = {}; // rather than old values
      if (root.active) restart.start();
    }
  }

  Timer {
    id: restart
    interval: 5000
    onTriggered: monitor.running = root.active
  }
}
