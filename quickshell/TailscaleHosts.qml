// The computers on the Tailscale network and the services that answer on them, for the
// panel (TailscalePanel.qml). Also opens the connections.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  // On while the panel is open. Nothing is checked otherwise.
  property bool active: false

  // Of Tailscale, such as Running or Stopped. Empty if its service is stopped, and null
  // before the first check.
  property var state: null
  property var hosts: [] // see tailscale-hosts.py

  function read(line: string): void {
    let found;
    try {
      found = JSON.parse(line);
    } catch (error) {
      return;
    }
    // Keep the buttons while the services are checked again
    const known = {};
    for (const host of hosts) known[host.address] = host.services;
    for (const host of found.hosts) {
      if (host.services === null && host.online) host.services = known[host.address] ?? null;
    }
    state = found.state;
    hosts = found.hosts;
  }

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

  // Not more often: each check is a connection without a login to the SSH servers, which
  // log them, and refuse computers that make many
  Timer {
    interval: 20000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: check.running = true
  }

  Process {
    id: check
    command: ["python3", Quickshell.shellPath("tailscale-hosts.py")]
    stdout: SplitParser {
      onRead: line => root.read(line)
    }
  }
}
