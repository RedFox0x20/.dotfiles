// The brightness of the monitors, read and set by brightness.py. Monitors take up to a
// second to answer, so changes are shown at once and sent one at a time.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  property var monitors: [] // { bus, name, brightness }, in percent
  property string error: ""

  property var pending: ({}) // the last value chosen for each bus that isn't sent yet
  property real checked: 0

  // Not each time the panel opens, as the monitor's own buttons are rarely used
  function refresh(): void {
    if (list.running || Date.now() - checked < 60000) return;
    checked = Date.now();
    list.running = true;
  }

  function set(bus: int, value: int): void {
    monitors = monitors.map(monitor => monitor.bus === bus ? Object.assign({}, monitor, { brightness: value }) : monitor);
    pending[bus] = value;
    send();
  }

  function send(): void {
    const bus = Object.keys(pending)[0];
    if (bus === undefined || change.running) return;
    const value = pending[bus];
    delete pending[bus];
    change.exec(["python3", Quickshell.shellPath("brightness.py"), "set", bus, `${value}`]);
  }

  // Look again when a monitor is connected or removed
  Connections {
    target: Quickshell
    function onScreensChanged(): void { root.checked = 0; }
  }

  Process {
    id: change
    onExited: Qt.callLater(root.send)
  }

  Process {
    id: list
    command: ["python3", Quickshell.shellPath("brightness.py"), "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        let found = { monitors: [], error: "Could not read the brightness" };
        try {
          found = JSON.parse(text);
        } catch (error) {
          console.warn("Unexpected output of brightness.py:", text);
        }
        root.error = found.error;
        // Changed in the meantime: the newer value counts
        if (!change.running && Object.keys(root.pending).length === 0) root.monitors = found.monitors;
        else root.checked = 0;
      }
    }
  }
}
