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
  property string lastBus: ""
  property real checked: 0
  property int waitingStep: 0 // from the keys, until the brightness is known

  // For the brightness keys (hypr/hyprland.lua)
  IpcHandler {
    target: "brightness"

    function up(): void { root.step(5); }
    function down(): void { root.step(-5); }
  }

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

  // Changes every monitor, in percent
  function step(change: int): void {
    if (checked === 0 || monitors.length === 0) refresh();
    if (list.running) {
      waitingStep += change;
      return;
    }
    apply(change);
  }

  function apply(change: int): void {
    for (const monitor of monitors) set(monitor.bus, Math.max(0, Math.min(100, monitor.brightness + change)));
  }

  function send(): void {
    // In turn, so that all monitors follow while a key is held
    const buses = Object.keys(pending);
    const bus = buses.find(bus => bus !== lastBus) ?? buses[0];
    if (bus === undefined || change.running) return;
    lastBus = bus;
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
    onExited: {
      const step = root.waitingStep;
      root.waitingStep = 0;
      if (step !== 0 && root.monitors.length > 0) root.apply(step);
    }
  }
}
