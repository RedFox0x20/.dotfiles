// The brightness of the monitors, read by brightness.py and set with ddcutil. Monitors are
// slow to answer, so changes are shown at once, and values that are already out of date
// are not sent.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  property var monitors: [] // { bus, name, brightness, max }, the brightness in percent
  property string error: ""

  property var writers: ({}) // by bus
  property real checked: 0
  property int waitingStep: 0 // from the keys, until the brightness is known

  // For the brightness keys (hypr/hyprland.lua)
  IpcHandler {
    target: "brightness"

    function up(): void { root.step(5); }
    function down(): void { root.step(-5); }
  }

  // At the start, so that the first press of a key doesn't have to wait
  Component.onCompleted: refresh()

  // Not each time the panel opens, as the monitor's own buttons are rarely used
  function refresh(): void {
    if (list.running || Date.now() - checked < 60000) return;
    // Monitors often don't answer while they are changing
    if (Object.values(writers).some(writer => writer.busy)) return;
    checked = Date.now();
    list.running = true;
  }

  function set(bus: int, value: int): void {
    monitors = monitors.map(monitor => monitor.bus === bus ? Object.assign({}, monitor, { brightness: value }) : monitor);
    const monitor = monitors.find(monitor => monitor.bus === bus);
    if (!monitor) return;
    if (!writers[bus]) writers[bus] = writerComponent.createObject(root, { bus: bus });
    writers[bus].next = Math.round(monitor.max * value / 100);
    writers[bus].send();
  }

  // Changes every monitor, in percent
  function step(change: int): void {
    if (monitors.length === 0) {
      refresh();
      if (list.running) waitingStep += change;
      return;
    }
    for (const monitor of monitors) set(monitor.bus, Math.max(0, Math.min(100, monitor.brightness + change)));
  }

  function update(found: var): void {
    // A value chosen in the meantime counts
    const updated = found.map(monitor => {
      const known = monitors.find(other => other.bus === monitor.bus);
      return known && writers[monitor.bus]?.busy ? Object.assign({}, monitor, { brightness: known.brightness }) : monitor;
    });
    // Monitors sometimes don't answer, so keep those that are still connected
    const silent = monitors.filter(monitor => !found.some(other => other.name === monitor.name || other.bus === monitor.bus)
      && Quickshell.screens.some(screen => screen.name === monitor.name));
    monitors = [...updated, ...silent].sort((a, b) => a.name.localeCompare(b.name));
  }

  // Look again when a monitor is connected or removed, once it had time to start
  Connections {
    target: Quickshell
    function onScreensChanged(): void { settle.restart(); }
  }

  Timer {
    id: settle
    interval: 3000
    onTriggered: {
      root.checked = 0;
      root.refresh();
    }
  }

  // One for each monitor, so that they change at the same time
  Component {
    id: writerComponent

    Process {
      id: writer

      required property int bus
      property int next: -1 // the last value chosen that isn't sent yet
      property int sent: -1
      property bool retried: false
      readonly property bool busy: running || next >= 0

      function send(): void {
        if (running || list.running || next < 0) return;
        sent = next;
        next = -1;
        // Without the checks before and after, which take longer than the change. 10 is
        // the number of the brightness in the MCCS standard.
        exec(["timeout", "5", "ddcutil", "--bus", `${bus}`, "--skip-ddc-checks", "--noverify", "setvcp", "10", `${sent}`]);
      }

      onExited: exitCode => {
        // Once more if it failed, unless there is a newer value
        const retry = exitCode !== 0 && !retried && next < 0;
        if (retry) next = sent;
        retried = retry;
        Qt.callLater(send);
      }
    }
  }

  Process {
    id: list
    command: ["python3", Quickshell.shellPath("brightness.py")]
    stdout: StdioCollector {
      onStreamFinished: {
        let found = { monitors: [], error: "Could not read the brightness" };
        try {
          found = JSON.parse(text);
        } catch (error) {
          console.warn("Unexpected output of brightness.py:", text);
        }
        root.error = found.error;
        root.update(found.monitors);
        const step = root.waitingStep;
        root.waitingStep = 0;
        if (step !== 0 && root.monitors.length > 0) root.step(step);
      }
    }
    onExited: Qt.callLater(() => Object.values(root.writers).forEach(writer => writer.send()))
  }
}
