// The data and actions of Tailscale, for the control panel and for the panel with its
// computers (TailscalePanel.qml).
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  // On while either panel is open. Nothing is checked otherwise.
  property bool active: false
  // On while the panel with the computers is open. Only it shows their services.
  property bool showServices: false

  // Of Tailscale, such as Running or Stopped. Empty if its service is stopped, and null
  // before the first check.
  property var state: null
  property var hosts: [] // see tailscale-hosts.py
  property var services: ({}) // by address, without those that aren't checked yet
  property bool busy: false // connecting, disconnecting or changing the exit node

  readonly property bool on: state === "Running"
  readonly property bool canSwitch: !!state && state !== "NeedsLogin" && !busy
  readonly property string summary: {
    if (busy) return "Waiting…";
    if (state === null) return "Checking…";
    if (state === "") return "Not running";
    if (state === "NeedsLogin") return "Sign in with: tailscale up";
    if (!on) return "Off";
    const exit = hosts.find(host => host.isExit);
    if (exit) return `Internet through ${exit.name}${exit.online ? "" : ", which is offline"}`;
    const online = hosts.filter(host => host.online).length; // with this computer, as in the list
    return `${online} ${online === 1 ? "device" : "devices"} online`;
  }

  function parseJson(text: string): var {
    try {
      return JSON.parse(text);
    } catch (error) {
      return null; // no output, after an error
    }
  }

  // Works without a password, as this user is the operator (modules/nixos/tailscale.nix)
  function run(command: list<string>): void {
    if (action.running) return;
    busy = true;
    action.exec(["timeout", "15", "tailscale", ...command]);
  }
  // "up" without options, even --timeout: with any, it refuses to run unless every setting
  // that isn't the default is repeated
  function setOn(on: bool): void { run([on ? "up" : "down"]); }
  // An empty address stops using one
  function setExitNode(address: string): void { run(["set", `--exit-node=${address}`]); }

  // The programs are installed by modules/home/remote-clients.nix
  function command(service: var): list<string> {
    switch (service.id) {
    case "ssh":
      // Stays open after an error, which has status 255, so that it can be read.
      // Other computers often don't know the terminal type of kitty.
      return ["kitty", "--title", `SSH ${service.target}`, "sh", "-c", `
        TERM=xterm-256color ssh -- "$1"
        [ $? -ne 255 ] || { printf '\\nPress Enter to close '; read -r _; }`, "sh", service.target];
    case "rdp": return ["remmina", "-c", `rdp://${service.target}`];
    case "vnc": return ["vncviewer", service.target];
    case "files": return ["dolphin", "--new-window", service.target];
    default: return ["xdg-open", service.target];
    }
  }

  // In a unit of its own, as the application would otherwise close when the bar restarts
  function connect(service: var): void {
    Quickshell.execDetached(["uwsm", "app", "--", ...command(service)]);
  }

  Timer {
    interval: 3000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: status.running = true
  }

  // Not more often: each check is a connection without a login to the SSH servers, which
  // log them, and refuse computers that make many
  Timer {
    interval: 20000
    running: root.showServices && root.on
    repeat: true
    triggeredOnStart: true
    onTriggered: check.running = true
  }

  Process {
    id: action
    onExited: status.running = true
  }

  Process {
    id: status
    command: ["python3", Quickshell.shellPath("tailscale-hosts.py"), "status"]
    stdout: StdioCollector {
      onStreamFinished: {
        const found = root.parseJson(text);
        root.busy = action.running;
        root.state = found?.state ?? "";
        root.hosts = found?.hosts ?? [];
      }
    }
  }

  Process {
    id: check
    command: ["python3", Quickshell.shellPath("tailscale-hosts.py"), "services"]
    stdout: StdioCollector {
      onStreamFinished: root.services = root.parseJson(text) ?? root.services
    }
  }
}
