// The data and actions of the control panel (ControlPanel.qml). It is kept apart from
// the look, so that preview.qml can show the panel with made-up values.
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import QtQuick

Scope {
  id: root

  // On while the panel is shown. Nothing is checked otherwise.
  property bool active: false

  // The part that is unfolded: wifi, bluetooth, tailscale, output, input, or empty
  property string section: ""

  property var drives: [] // see SystemUsage.qml

  // An application was opened, so the panel can go
  signal opened

  function toggleSection(name: string): void { section = section === name ? "" : name; }

  // In a unit of its own, as the application would otherwise close when the bar restarts
  function run(command: list<string>): void {
    Quickshell.execDetached(["uwsm", "app", "--", ...command]);
    opened();
  }

  onActiveChanged: {
    if (active) {
      brightness.refresh();
    } else {
      section = "";
      askPassword = "";
      wifiError = "";
      if (bluetooth.discovering) scanBluetooth(false);
    }
  }

  // WiFi

  readonly property var wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) ?? null
  readonly property var wifiNetworks: wifiDevice?.networks.values ?? []

  readonly property var wifi: ({
    available: wifiDevice !== null,
    enabled: Networking.wifiEnabled,
    network: wifiNetworks.find(network => network.connected)?.name ?? ""
  })

  // The signal is in steps, so that the order doesn't change all the time
  readonly property var networks: section !== "wifi" ? [] : wifiNetworks.filter(network => network.name).map(network => ({
    name: network.name,
    signal: Math.ceil(network.signalStrength * 4),
    connected: network.connected,
    busy: network.stateChanging,
    known: network.known,
    secured: ![WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security)
  })).sort((a, b) => b.connected - a.connected || b.known - a.known || b.signal - a.signal || a.name.localeCompare(b.name))

  // The network that needs a password, or empty
  property string askPassword: ""
  property string wifiError: ""

  // The network being connected to, to notice when that fails
  property var attempt: null

  // Scanning makes the connection slower for a moment, so only with the list open
  Binding {
    target: root.wifiDevice
    when: root.wifiDevice !== null
    property: "scannerEnabled"
    value: root.active && root.section === "wifi"
  }

  Connections {
    target: root.attempt

    function onConnectionFailed(reason: int): void {
      const name = root.attempt.name;
      root.wifiError = `Could not connect to ${name}`;
      if ([ConnectionFailReason.NoSecrets, ConnectionFailReason.WifiAuthTimeout].includes(reason)
          && root.takesPassword(root.attempt) && root.section === "wifi") root.askPassword = name;
    }
  }

  function takesPassword(network: var): bool {
    return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security);
  }

  function setWifi(on: bool): void {
    askPassword = "";
    wifiError = "";
    Networking.wifiEnabled = on;
  }

  function toggleNetwork(name: string): void {
    const network = wifiNetworks.find(network => network.name === name);
    if (!network) return;
    askPassword = "";
    wifiError = "";
    attempt = network;
    if (network.connected) network.disconnect();
    else if (!network.known && takesPassword(network)) askPassword = name;
    else network.connect();
  }

  function submitPassword(password: string): void {
    const network = wifiNetworks.find(network => network.name === askPassword);
    askPassword = "";
    wifiError = "";
    attempt = network ?? null;
    network?.connectWithPsk(password);
  }

  // Bluetooth. Blueman's applet asks for the codes when pairing.

  readonly property var adapter: Bluetooth.defaultAdapter

  readonly property var bluetooth: ({
    available: adapter !== null,
    enabled: adapter?.enabled ?? false,
    discovering: adapter?.discovering ?? false,
    connected: (adapter?.devices.values ?? []).filter(device => device.connected).map(device => device.name)
  })

  // New devices are only listed with a name; the others are mostly beacons
  readonly property var bluetoothDevices: section !== "bluetooth" ? [] : (adapter?.devices.values ?? [])
    .filter(device => device.paired || device.deviceName)
    .map(device => ({
      id: device.address,
      name: device.name,
      connected: device.connected,
      paired: device.paired,
      busy: device.pairing || [BluetoothDeviceState.Connecting, BluetoothDeviceState.Disconnecting].includes(device.state),
      battery: device.batteryAvailable ? Math.round(device.battery * 100) : null
    })).sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))

  function setBluetooth(on: bool): void { if (adapter) adapter.enabled = on; }
  function scanBluetooth(on: bool): void { if (adapter) adapter.discovering = on; }

  function toggleBluetoothDevice(id: string): void {
    const device = adapter?.devices.values.find(device => device.address === id);
    if (!device) return;
    if (device.connected) {
      device.disconnect();
    } else if (device.paired) {
      device.connect();
    } else {
      device.trusted = true; // so that it can connect by itself later
      device.pair();
    }
  }

  // Tailscale

  property var tailscale: ({ available: false, running: false, needsLogin: false, busy: false })
  property var tailscaleDevices: []

  function readTailscale(text: string): void {
    let status = null;
    try {
      status = JSON.parse(text);
    } catch (error) {} // no output when the service is stopped
    tailscale = {
      available: status !== null,
      running: status?.BackendState === "Running",
      needsLogin: status?.BackendState === "NeedsLogin",
      busy: tailscaleAction.running
    };
    // The host name of phones is often "localhost", so use the name on the network
    tailscaleDevices = Object.values(status?.Peer ?? {}).map(peer => ({
      name: peer.DNSName?.split(".")[0] || peer.HostName,
      address: peer.TailscaleIPs?.[0] ?? "",
      online: peer.Online === true,
      offersExit: peer.ExitNodeOption === true,
      isExit: peer.ExitNode === true
    })).sort((a, b) => b.online - a.online || a.name.localeCompare(b.name));
  }

  // Works without a password, as this user is the operator (modules/nixos/tailscale.nix)
  function tailscaleCommand(command: list<string>): void {
    if (tailscaleAction.running) return;
    tailscale = Object.assign({}, tailscale, { busy: true });
    tailscaleAction.exec(["timeout", "15", "tailscale", ...command]);
  }
  // "up" without options, even --timeout: with any, it refuses to run unless every setting
  // that isn't the default is repeated
  function setTailscale(on: bool): void { tailscaleCommand([on ? "up" : "down"]); }
  function setExitNode(address: string): void { tailscaleCommand(["set", `--exit-node=${address}`]); }

  function copy(text: string): void { Quickshell.execDetached(["wl-copy", "--", text]); }

  Process {
    id: tailscaleAction
    onExited: tailscaleStatus.running = true
  }

  Process {
    id: tailscaleStatus
    command: ["tailscale", "status", "--json"]
    stdout: StdioCollector {
      onStreamFinished: root.readTailscale(text)
    }
  }

  Timer {
    interval: 3000
    running: root.active
    repeat: true
    triggeredOnStart: true
    onTriggered: tailscaleStatus.running = true
  }

  // Sound

  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property PwNode source: Pipewire.defaultAudioSource

  // Volume is only available for tracked devices
  PwObjectTracker {
    objects: [root.sink, root.source]
  }

  function describe(node: var): var {
    return {
      available: node?.audio != null,
      name: node ? node.description || node.name : "",
      volume: node?.audio?.volume ?? 0,
      muted: node?.audio?.muted ?? false
    };
  }

  function audioDevices(sinks: bool, current: var): var {
    return Pipewire.nodes.values.filter(node => node.audio && !node.isStream && node.isSink === sinks)
      .map(node => ({ id: node.id, name: node.description || node.name, current: node === current }))
      .sort((a, b) => a.name.localeCompare(b.name));
  }

  readonly property var output: describe(sink)
  readonly property var input: describe(source)
  readonly property var outputs: section === "output" ? audioDevices(true, sink) : []
  readonly property var inputs: section === "input" ? audioDevices(false, source) : []

  function audioOf(kind: string): var { return (kind === "output" ? sink : source)?.audio ?? null; }

  function setVolume(kind: string, volume: real): void {
    const audio = audioOf(kind);
    if (audio) audio.volume = Math.max(0, Math.min(1, volume));
  }

  function toggleMuted(kind: string): void {
    const audio = audioOf(kind);
    if (audio) audio.muted = !audio.muted;
  }

  function chooseAudio(kind: string, id: int): void {
    const node = Pipewire.nodes.values.find(node => node.id === id);
    if (!node) return;
    if (kind === "output") Pipewire.preferredDefaultAudioSink = node;
    else Pipewire.preferredDefaultAudioSource = node;
  }

  // Brightness

  readonly property alias monitors: brightness.monitors
  readonly property alias brightnessError: brightness.error
  function setBrightness(bus: int, value: int): void { brightness.set(bus, value); }

  Brightness {
    id: brightness
  }

  // Storage

  // Also keeps the list of applications loaded, which starts empty
  readonly property var fileManagers: DesktopEntries.applications.values
    .filter(app => app.categories.includes("FileManager") && !app.runInTerminal)

  // The default application for folders if that is a file manager, as it can also be an
  // editor such as VS Code. Otherwise one that is installed, or null.
  function fileManager(defaultId: string): var {
    return fileManagers.find(app => app.id === defaultId) ?? fileManagers[0] ?? null;
  }

  function openDrive(path: string): void {
    folderDefault.path = path;
    folderDefault.running = true;
  }

  Process {
    id: folderDefault

    property string path: ""

    command: ["xdg-mime", "query", "default", "inode/directory"]
    stdout: StdioCollector {
      onStreamFinished: {
        const app = root.fileManager(text.trim().replace(/\.desktop$/, ""));
        root.run([...(app?.command ?? ["xdg-open"]), folderDefault.path]);
      }
    }
  }
}
