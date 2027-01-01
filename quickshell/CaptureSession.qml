// What is being captured: the options chosen in the toolbar, and the area, window or
// desktop that the pointer selects. Shared by the overlays of all monitors, so every
// position is in the coordinates of the whole desktop.
import QtQuick

QtObject {
  id: root

  // Rectangles as { x, y, width, height }. Monitors also have a name.
  property var monitors: []
  property var windows: [] // on screen now, the topmost first

  property string action: "screenshot" // or "record"
  property string target: "region" // or "window", "monitor" or "screen" (all monitors)
  property bool sound: true
  property bool microphone: false
  property int delay: 0 // in seconds
  readonly property list<int> delays: [0, 3, 5, 10]

  // Whether a recording runs, which can then be stopped instead of starting another
  property bool recording: false
  readonly property bool canSelect: !(action === "record" && recording)

  property var pointer: null // { x, y }, or null until it moves
  property var dragStart: null

  // Only one monitor can be recorded at a time
  readonly property var targets: [
    { id: "region", label: "Area", icon: "\u{f0a6d}", hint: "Drag to select an area" },
    { id: "window", label: "Window", icon: "\u{f05af}", hint: "Click a window" },
    { id: "monitor", label: "Desktop", icon: "\u{f0379}", hint: "Click a desktop" },
    { id: "screen", label: "All desktops", icon: "\u{f037a}", hint: "Press Enter for all desktops" }
  ].filter(target => action !== "record" || target.id !== "screen")

  // What would be captured now, or null
  readonly property var selection: {
    if (!canSelect) return null;
    switch (target) {
    case "region": return dragStart && pointer ? between(dragStart, pointer) : null;
    case "window": return at(windows, pointer);
    case "monitor": return at(monitors, pointer);
    default: return bounds(monitors);
    }
  }

  signal closed
  signal chosen(command: list<string>, delay: int, area: var)

  onActionChanged: if (action === "record" && target === "screen") target = "monitor"
  onTargetChanged: dragStart = null

  function reset(): void {
    action = "screenshot";
    target = "region";
    delay = 0;
    pointer = null;
    dragStart = null;
  }

  function contains(area: var, point: var): bool {
    return point.x >= area.x && point.x < area.x + area.width && point.y >= area.y && point.y < area.y + area.height;
  }

  function at(areas: var, point: var): var {
    return point ? areas.find(area => contains(area, point)) ?? null : null;
  }

  function bounds(areas: var): var {
    if (areas.length === 0) return null;
    const x = Math.min(...areas.map(area => area.x));
    const y = Math.min(...areas.map(area => area.y));
    return {
      x: x,
      y: y,
      width: Math.max(...areas.map(area => area.x + area.width)) - x,
      height: Math.max(...areas.map(area => area.y + area.height)) - y
    };
  }

  // The area between two points. A recording stays on the monitor where it starts.
  function between(from: var, to: var): var {
    const limit = action === "record" ? at(monitors, from) : bounds(monitors);
    if (!limit) return null;
    const clampX = x => Math.max(limit.x, Math.min(limit.x + limit.width, Math.round(x)));
    const clampY = y => Math.max(limit.y, Math.min(limit.y + limit.height, Math.round(y)));
    const x = Math.min(clampX(from.x), clampX(to.x));
    const y = Math.min(clampY(from.y), clampY(to.y));
    return {
      x: x,
      y: y,
      width: Math.max(clampX(from.x), clampX(to.x)) - x,
      height: Math.max(clampY(from.y), clampY(to.y)) - y
    };
  }

  function press(x: real, y: real): void {
    pointer = { x: x, y: y };
    if (canSelect && target === "region") dragStart = pointer;
  }

  function move(x: real, y: real): void {
    pointer = { x: x, y: y };
  }

  function release(x: real, y: real): void {
    pointer = { x: x, y: y };
    // A click, or a hand that shook a little, is not an area
    const tooSmall = target === "region" && (!selection || selection.width < 5 || selection.height < 5);
    if (!tooSmall) confirm();
    dragStart = null;
  }

  function chooseTarget(id: string): void {
    target = id;
    // There is nothing to point at
    if (id === "screen") confirm();
  }

  function moveTarget(step: int): void {
    const index = targets.findIndex(other => other.id === target);
    target = targets[(index + step + targets.length) % targets.length].id;
  }

  function nextDelay(): void {
    delay = delays[(delays.indexOf(delay) + 1) % delays.length];
  }

  function stop(): void {
    chosen(["screen-record", "stop"], 0, null);
  }

  // The commands are defined in modules/home/capture.nix
  function confirm(): void {
    if (!canSelect) {
      stop();
      return;
    }
    if (!selection) return;

    const area = `${selection.x},${selection.y} ${selection.width}x${selection.height}`;
    const what = target === "screen" ? ["screen"]
      : target === "monitor" ? ["monitor", selection.name]
      : ["region", area];
    chosen(action === "record"
      ? ["screen-record", "start", ...what, ...(sound ? ["sound"] : []), ...(microphone ? ["microphone"] : [])]
      : ["screenshot", ...what], delay, selection);
  }
}
