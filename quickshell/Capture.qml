// Screenshots and recordings: the interface on every monitor (CaptureOverlay.qml), and
// whether a recording runs. The programs are in modules/home/capture.nix.
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
  id: root

  required property string fontFamily
  required property color background
  required property color foreground
  required property color muted
  required property color accent
  required property color failed

  property bool shown: false
  property string toolbarMonitor: ""

  readonly property bool recording: recordingSince > 0
  property real recordingSince: 0 // in seconds since 1970, or 0

  // The seconds until a delayed screenshot or recording, or 0
  property int countdown: 0
  property var countdownArea: null
  property var flashArea: null // lit up after a screenshot, or null
  readonly property bool countdownRecords: run.command[0] === "screen-record"

  function cancelCountdown(): void { countdown = 0; }

  function stopRecording(): void {
    Quickshell.execDetached(["screen-record", "stop"]);
  }

  // The area of a screenshot, from the arguments of the command
  function areaOf(what: string): var {
    const monitors = captureSession.monitors;
    if (what === "screen") return captureSession.bounds(monitors);
    const monitor = what.match(/^monitor (.+)$/);
    if (monitor) return monitors.find(other => other.name === monitor[1]) ?? null;
    const region = what.match(/^region (-?\d+),(-?\d+) (\d+)x(\d+)$/)?.slice(1).map(Number);
    return region ? { x: region[0], y: region[1], width: region[2], height: region[3] } : null;
  }

  // The windows that can be seen, the topmost first. Hyprland doesn't tell the order,
  // so this follows from the kind of window and when it last had the focus.
  function visibleWindows(): var {
    const windows = [];
    for (const monitor of Hyprland.monitors.values) {
      const special = monitor.lastIpcObject.specialWorkspace?.id || null; // 0 if none
      for (const toplevel of Hyprland.toplevels.values) {
        const window = toplevel.lastIpcObject;
        if (!window.at || window.monitor !== monitor.id || !window.mapped || window.hidden) continue;
        const onSpecial = window.workspace.id === special;
        if (!onSpecial && !window.pinned && window.workspace.id !== monitor.activeWorkspace?.id) continue;

        // Only the part on its monitor
        const screen = Quickshell.screens.find(screen => screen.name === monitor.name);
        if (!screen) continue;
        const x = Math.max(window.at[0], screen.x);
        const y = Math.max(window.at[1], screen.y);
        const width = Math.min(window.at[0] + window.size[0], screen.x + screen.width) - x;
        const height = Math.min(window.at[1] + window.size[1], screen.y + screen.height) - y;
        if (width <= 0 || height <= 0) continue;

        const layer = onSpecial ? 0 : window.fullscreen ? 1 : window.floating ? 2 : 3;
        windows.push({ x, y, width, height, layer, focus: window.focusHistoryID });
      }
    }
    return windows.sort((a, b) => a.layer - b.layer || a.focus - b.focus);
  }

  IpcHandler {
    target: "capture"

    function toggle(): void {
      if (root.shown) close();
      else open();
    }
    function open(): void {
      if (root.shown) return;
      // Only cancels, so that the same key stops a countdown without seeing the bar
      if (root.countdown > 0) {
        root.cancelCountdown();
        return;
      }
      // The sizes of windows are only updated on request
      Hyprland.refreshMonitors();
      Hyprland.refreshToplevels();
      captureSession.reset();
      root.toolbarMonitor = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
      root.shown = true;
    }
    function close(): void { root.shown = false; }
    // Called by screenshot once it has the picture, with its own arguments
    function flash(what: string): void {
      root.flashArea = root.areaOf(what);
      flashEnd.restart();
    }
    // Called by screen-record when a recording starts or ends
    function refresh(): void { recordingState.running = true; }
  }

  CaptureSession {
    id: captureSession

    monitors: Quickshell.screens.map(screen => ({
      name: screen.name, x: screen.x, y: screen.y, width: screen.width, height: screen.height
    }))
    windows: root.shown ? root.visibleWindows() : []
    recording: root.recording
    onClosed: root.shown = false
    onChosen: (command, delay, area) => {
      root.shown = false;
      run.command = command;
      root.countdownArea = area;
      root.countdown = delay;
      if (delay === 0) run.start();
    }
  }

  Timer {
    interval: 1000
    running: root.countdown > 0
    repeat: true
    onTriggered: {
      root.countdown--;
      if (root.countdown === 0) run.start();
    }
  }

  // A little longer than the flash in CaptureArea.qml
  Timer {
    id: flashEnd

    interval: 600
    onTriggered: root.flashArea = null
  }

  // Gives the interface and the countdown time to disappear, so that they
  // aren't in the picture
  Timer {
    id: run

    property list<string> command

    interval: 100
    onTriggered: Quickshell.execDetached(command)
  }

  // A recording is a systemd service, so it goes on when Quickshell restarts
  Process {
    id: recordingState

    running: true
    command: ["systemctl", "--user", "show", "--timestamp=unix", "--property=ActiveState,ActiveEnterTimestamp",
      "screen-recording.service"]
    stdout: StdioCollector {
      onStreamFinished: root.recordingSince = /^ActiveState=active$/m.test(text)
        ? Number(text.match(/^ActiveEnterTimestamp=@(\d+)/m)?.[1] ?? 0) : 0
    }
  }

  Variants {
    model: root.countdown > 0 ? Quickshell.screens : []

    CaptureAreaWindow {
      area: root.countdownArea
      background: root.background
      foreground: root.foreground
      accent: root.accent
      seconds: root.countdown
    }
  }

  Variants {
    model: root.flashArea ? Quickshell.screens : []

    CaptureAreaWindow {
      area: root.flashArea
      background: root.background
      foreground: root.foreground
      accent: root.accent
    }
  }

  Variants {
    model: root.shown ? Quickshell.screens : []

    PanelWindow {
      id: overlay

      required property ShellScreen modelData

      screen: modelData
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore // cover the bar too
      WlrLayershell.namespace: "capture" // has no animation, see hypr/hyprland.lua
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      CaptureOverlay {
        anchors.fill: parent
        session: captureSession
        originX: overlay.modelData.x
        originY: overlay.modelData.y
        showToolbar: overlay.modelData.name === root.toolbarMonitor
        fontFamily: root.fontFamily
        background: root.background
        foreground: root.foreground
        muted: root.muted
        accent: root.accent
        failed: root.failed
      }
    }
  }
}
