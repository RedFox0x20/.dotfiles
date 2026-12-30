// The state of the SSH and VNC servers and the key agents, and this computer's
// addresses. Checked every few seconds; also starts and stops the services.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
  id: root

  // Off while nothing shows the information
  property bool active: true

  // On while the panel is open. Only it shows which applications provide the agents.
  property bool showProviders: false

  // Empty when not connected
  property string lanAddress: ""
  property string tailscaleAddress: ""

  // The ID of the service being started or stopped, or empty
  property string busy: ""

  // systemd's ActiveState of each unit
  property var systemStates: ({})
  property var userStates: ({})

  // The application behind each agent, by service ID (agent-providers.py)
  property var providers: ({})

  // system: a system service, so starting and stopping asks for the password
  // remember: stays off after a restart when stopped here. The file <id>.off
  // keeps the unit from starting (modules/home/vnc.nix, hosts/nixos/remote-access.nix).
  readonly property var units: [
    { id: "ssh", label: "SSH", name: "SSH server", unit: "sshd.service", system: true, remember: true },
    { id: "vnc", label: "VNC", name: "VNC server", unit: "w0vncserver.service", remember: true },
    { id: "ssh-agent", label: "SSH agent", name: "SSH agent", unit: "ssh-agent.service" },
    // The socket, which starts the agent when something needs it. Stopping it
    // stops the agent too.
    { id: "gpg-agent", label: "GPG agent", name: "GPG agent", unit: "gpg-agent.socket" }
  ]

  readonly property var services: units.map(unit => Object.assign({
    state: (unit.system ? systemStates : userStates)[unit.unit] ?? "unknown",
    provider: providers[unit.id] ?? ""
  }, unit))

  readonly property string offDirectory: `${Quickshell.env("HOME")}/.local/state/remote-access`

  // Run with the .off file and a systemctl command. The file only changes if the
  // command works, as it doesn't when the password dialog is cancelled.
  readonly property string rememberStart: `
    if [ -e "$1" ]; then was_off=1; else was_off=; fi
    file=$1; shift
    rm -f -- "$file"
    "$@" || { [ -z "$was_off" ] || : > "$file"; exit 1; }`
  readonly property string rememberStop: `
    file=$1; shift
    "$@" && mkdir -p -- "\${file%/*}" && : > "$file"`

  function refresh(): void {
    systemUnits.running = true;
    userUnits.running = true;
    lan.running = true;
    tailscale.running = true;
    if (root.showProviders) agentProviders.running = true;
  }

  onShowProvidersChanged: if (showProviders) agentProviders.running = true

  function setRunning(service: var, run: bool): void {
    if (root.busy) return;
    root.busy = service.id;
    const command = ["systemctl", ...(service.system ? [] : ["--user"]), run ? "start" : "stop", service.unit];
    action.exec(service.remember
      ? ["sh", "-c", run ? rememberStart : rememberStop, "sh", `${offDirectory}/${service.id}.off`, ...command]
      : command);
  }

  function parseStates(text: string): var {
    const states = {};
    for (const block of text.trim().split("\n\n")) {
      const id = block.match(/^Id=(.*)$/m)?.[1];
      if (id) states[id] = block.match(/^ActiveState=(.*)$/m)?.[1] ?? "unknown";
    }
    return states;
  }

  function parseJson(text: string): var {
    try {
      return JSON.parse(text);
    } catch (error) {
      return []; // no output, such as when Tailscale is off
    }
  }

  function showCommand(system: bool): list<string> {
    return ["systemctl", ...(system ? [] : ["--user"]), "show", "--property=Id,ActiveState",
      ...root.units.filter(unit => !!unit.system === system).map(unit => unit.unit)];
  }

  Timer {
    interval: 5000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Process {
    id: action
    onExited: {
      root.busy = "";
      root.refresh();
    }
  }

  Process {
    id: systemUnits
    command: root.showCommand(true)
    stdout: StdioCollector {
      onStreamFinished: root.systemStates = root.parseStates(text)
    }
  }

  Process {
    id: userUnits
    command: root.showCommand(false)
    stdout: StdioCollector {
      onStreamFinished: root.userStates = root.parseStates(text)
    }
  }

  Process {
    id: agentProviders
    command: ["python3", Quickshell.shellPath("agent-providers.py")]
    stdout: StdioCollector {
      onStreamFinished: {
        const found = root.parseJson(text);
        root.providers = Array.isArray(found) ? {} : found; // an array after an error
      }
    }
  }

  // The address used for the default route, so not that of a VPN or container
  Process {
    id: lan
    command: ["ip", "-json", "-4", "route", "show", "default"]
    stdout: StdioCollector {
      onStreamFinished: {
        const routes = root.parseJson(text).filter(route => route.prefsrc);
        routes.sort((a, b) => (a.metric ?? 0) - (b.metric ?? 0));
        root.lanAddress = routes[0]?.prefsrc ?? "";
      }
    }
  }

  Process {
    id: tailscale
    command: ["ip", "-json", "-4", "address", "show", "dev", "tailscale0"]
    stdout: StdioCollector {
      onStreamFinished: root.tailscaleAddress = root.parseJson(text)[0]?.addr_info?.[0]?.local ?? ""
    }
    stderr: StdioCollector {} // an error when Tailscale is off
  }
}
