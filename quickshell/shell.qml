// A simple top bar: workspaces, services, system usage, clock, drives, addresses,
// volume, microphone and tray. Also the control panel, the power menu, and the interface
// for screenshots and recordings.
//
// Show or hide it with Super+B (hypr/hyprland.lua), or from a terminal:
//   qs ipc call bar toggle|open|close
// The control panel opens with the pointer in the top right corner, or with:
//   qs ipc call controls toggle|open|close
// The power menu is on Super+Escape:
//   qs ipc call powermenu toggle|open|close
// Screenshots and recordings are on Print:
//   qs ipc call capture toggle|open|close
//
// Tray menus need QApplication. Changing this line needs a restart of the bar:
//   systemctl --user restart quickshell
//@ pragma UseQApplication
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

ShellRoot {
  id: root

  // Look
  readonly property int barHeight: 32
  // Only for icons, the power menu and Capture.qml. Other text uses BarText.qml.
  readonly property string fontFamily: "JetBrainsMono Nerd Font"
  // Matches the desktop background (misc.background_color in hypr/hyprland.lua)
  readonly property color barBackground: "#000000"
  readonly property color background: "#1e212a"
  readonly property color foreground: "#e6e8ee"
  readonly property color muted: "#8b91a3"
  readonly property color accent: "#ff8cc6"
  readonly property color failed: "#ff6b6b"

  property bool barVisible: true

  IpcHandler {
    target: "bar"

    function toggle(): void { root.barVisible = !root.barVisible; }
    // Not "show", which qs takes as its own subcommand
    function open(): void { root.barVisible = true; }
    function close(): void { root.barVisible = false; }
  }

  property bool powerMenuOpen: false
  // Set on opening, so the menu stays put when the focus moves
  property ShellScreen powerMenuScreen: null

  IpcHandler {
    target: "powermenu"

    function toggle(): void {
      if (root.powerMenuOpen) close();
      else open();
    }
    function open(): void {
      const name = Hyprland.focusedMonitor?.name;
      root.powerMenuScreen = Quickshell.screens.find(screen => screen.name === name) ?? Quickshell.screens[0];
      root.powerMenuOpen = true;
    }
    function close(): void { root.powerMenuOpen = false; }
  }

  LazyLoader {
    active: root.powerMenuOpen

    PanelWindow {
      screen: root.powerMenuScreen
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore // cover the bar too
      WlrLayershell.namespace: "power-menu"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      PowerMenu {
        anchors.fill: parent
        fontFamily: root.fontFamily
        background: root.background
        foreground: root.foreground
        muted: root.muted
        accent: root.accent
        onClosed: root.powerMenuOpen = false
        onChosen: command => {
          Quickshell.execDetached(command);
          root.powerMenuOpen = false;
        }
      }
    }
  }

  // The control panel. It opens with the pointer in the corner of the bar.
  HoverPanel {
    id: controlHover
  }

  IpcHandler {
    target: "controls"

    function toggle(): void {
      if (controlHover.screen) close();
      else open();
    }
    function open(): void {
      const name = Hyprland.focusedMonitor?.name;
      controlHover.screen = Quickshell.screens.find(screen => screen.name === name) ?? Quickshell.screens[0];
    }
    function close(): void { controlHover.screen = null; }
  }

  Controls {
    id: controlData
    active: controlHover.screen !== null
    drives: usage.storage
    onOpened: controlHover.screen = null
  }

  LazyLoader {
    active: controlHover.screen !== null

    PanelWindow {
      id: controlWindow

      screen: controlHover.screen
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore // the margin already leaves out the bar
      WlrLayershell.namespace: "control-panel"
      WlrLayershell.layer: WlrLayer.Overlay
      // Only takes the keyboard for the password of a network
      WlrLayershell.keyboardFocus: controlPanel.typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      margins.top: root.barHeight
      // With the space around the panel, so that the pointer can cross it
      implicitWidth: controlPanel.implicitWidth + 6
      implicitHeight: controlPanel.implicitHeight + 6

      anchors {
        top: true
        right: true
      }

      readonly property bool held: panelHover.hovered || controlPanel.dragging || controlPanel.typing
      onHeldChanged: controlHover.panelHeld = held
      Component.onDestruction: controlHover.panelHeld = false // closed under the pointer

      HoverHandler {
        id: panelHover
      }

      ControlPanel {
        id: controlPanel
        y: 6
        width: implicitWidth
        height: implicitHeight
        maximumHeight: (controlWindow.screen?.height ?? 1080) - root.barHeight - 12
        controls: controlData
        tailscale: tailscaleData
        onTailscaleClicked: {
          root.barVisible = true; // the panel hangs from the bar
          tailscaleHover.screen = controlHover.screen;
          controlHover.screen = null;
        }
        theme: root
      }
    }
  }

  Capture {
    id: capture
    fontFamily: root.fontFamily
    background: root.background
    foreground: root.foreground
    muted: root.muted
    accent: root.accent
    failed: root.failed
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }

  // The panel that starts and stops the services. It opens with the pointer on them.
  HoverPanel {
    id: serviceHover
  }

  SystemStatus {
    id: status
    active: root.barVisible
    showProviders: serviceHover.screen !== null && root.barVisible
  }

  // The panel with the Tailscale computers. It opens with the pointer on the address.
  HoverPanel {
    id: tailscaleHover
  }

  TailscaleHosts {
    id: tailscaleData
    showServices: tailscaleHover.screen !== null && root.barVisible
    active: showServices || controlHover.screen !== null
  }

  // The panel with the processor cores. It opens with the pointer on the processor's usage.
  HoverPanel {
    id: cpuHover
  }

  // The calendar. It opens with the pointer on the clock.
  HoverPanel {
    id: calendarHover
  }

  SystemUsage {
    id: usage
    active: root.barVisible
  }

  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property PwNode source: Pipewire.defaultAudioSource

  // Volume is only available for tracked devices
  PwObjectTracker {
    objects: [root.sink, root.source]
  }

  // Tray apps that aren't shown, by tray ID. Discord and Steam open from the app
  // launcher, Bluetooth is in the control panel, and Dolphin ejects USB drives.
  readonly property var hiddenTrayApps: /^(discord|steam|blueman|udiskie)(_|$)/i

  // Keeps the window list loaded. It starts empty, so without this the first
  // click would find no windows.
  readonly property var windows: Hyprland.toplevels

  // The open window of a tray app, or null. Tray IDs and window classes are
  // similar but not equal, such as blueman and blueman-manager.
  function trayWindow(item: SystemTrayItem): HyprlandToplevel {
    const id = item.id.toLowerCase();

    return root.windows.values.find(window => {
      const app = (window.wayland?.appId ?? "").toLowerCase();
      if (!id || !app) return false;
      return app === id || id.startsWith(`${app}_`) || app.startsWith(`${id}-`);
    }) ?? null;
  }

  // Go to the app's window, or have the app open it
  function openTrayApp(item: SystemTrayItem): void {
    const window = root.trayWindow(item);

    // Not window.wayland.activate(), which Hyprland ignores unless
    // misc.focus_on_activate is on
    if (window) Hyprland.dispatch(`hl.dsp.focus({ window = "address:0x${window.address}" })`);
    else item.activate();
  }

  // One bar per monitor
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: bar

      required property var modelData

      // Leaves room for the drives
      readonly property bool compact: width < 2400

      screen: modelData
      visible: root.barVisible
      color: root.barBackground
      implicitHeight: root.barHeight

      anchors {
        top: true
        left: true
        right: true
      }

      // Same width as the window borders
      Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 2
        color: root.accent
      }

      // Workspaces: click to switch
      Row {
        id: workspaces

        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Repeater {
          model: Hyprland.workspaces

          Rectangle {
            id: workspace

            required property HyprlandWorkspace modelData

            // Special workspaces (the scratchpad) have negative IDs
            visible: modelData.id > 0 && modelData.monitor?.name === bar.screen?.name
            width: 24
            height: 22
            radius: 6
            color: modelData.active ? root.accent : "transparent"

            BarText {
              anchors.centerIn: parent
              // Each monitor has 10 workspaces: 11 is the first of the second
              // monitor (workspacesPerMonitor in hypr/hyprland.lua)
              text: (workspace.modelData.id - 1) % 10 + 1
              color: workspace.modelData.active ? root.background : root.foreground
              font.weight: Font.DemiBold
            }

            MouseArea {
              anchors.fill: parent
              onClicked: workspace.modelData.activate()
            }
          }
        }
      }

      // SSH, VNC and key agents: opens the panel that starts and stops them
      ServiceIndicators {
        id: indicators

        anchors.left: workspaces.right
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        services: status.services
        foreground: root.foreground
        mutedColor: root.muted
        accent: root.accent
        failedColor: root.failed
      }

      HoverTrigger {
        anchors.fill: indicators
        anchors.margins: -10 // also around the services, up to the edges of the bar
        panel: serviceHover
        screen: bar.screen
      }

      PopupWindow {
        id: servicePopup

        visible: serviceHover.screen !== null && serviceHover.screen === bar.screen && root.barVisible
        onVisibleChanged: if (visible) cpuHover.screen = null // they can overlap
        color: "transparent"
        implicitWidth: Math.round(indicators.width)
        implicitHeight: servicePanel.implicitHeight
        anchor.window: bar
        anchor.rect.x: indicators.x
        anchor.rect.y: root.barHeight + 6

        readonly property bool held: visible && servicePanelHover.hovered
        onHeldChanged: serviceHover.panelHeld = held
        Component.onDestruction: if (held) serviceHover.panelHeld = false

        HoverHandler {
          id: servicePanelHover
        }

        ServicePanel {
          id: servicePanel

          anchors.fill: parent
          services: status.services
          busy: status.busy
          background: root.background
          foreground: root.foreground
          mutedColor: root.muted
          accent: root.accent
          failedColor: root.failed
          onSetRunning: (service, run) => status.setRunning(service, run)
        }
      }

      // Processor, graphics card and memory: the processor opens the panel with its cores
      UsageText {
        id: systemUsage

        anchors.left: indicators.right
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        items: usage.system
        availableWidth: clockText.x - x - 20
        foreground: root.foreground
        mutedColor: root.muted
        failedColor: root.failed
      }

      HoverTrigger {
        visible: systemUsage.visible && usage.system[0]?.label === "CPU"
        x: systemUsage.x - 7 // up to the text next to it
        width: systemUsage.firstWidth + 14
        height: parent.height
        panel: cpuHover
        screen: bar.screen
      }

      PopupWindow {
        id: cpuPopup

        visible: cpuHover.screen !== null && cpuHover.screen === bar.screen && root.barVisible
        onVisibleChanged: {
          if (!visible) return;
          serviceHover.screen = null; // they can overlap
          calendarHover.screen = null;
        }
        color: "transparent"
        implicitWidth: cpuPanel.implicitWidth
        implicitHeight: cpuPanel.implicitHeight
        anchor.window: bar
        anchor.rect.x: systemUsage.x
        anchor.rect.y: root.barHeight + 6

        readonly property bool held: visible && cpuPanelHover.hovered
        onHeldChanged: cpuHover.panelHeld = held
        Component.onDestruction: if (held) cpuHover.panelHeld = false

        HoverHandler {
          id: cpuPanelHover
        }

        CpuPanel {
          id: cpuPanel

          anchors.fill: parent
          cpu: usage.cpu
          hot: usage.cpuHot
          background: root.background
          foreground: root.foreground
          mutedColor: root.muted
          accent: root.accent
          failedColor: root.failed
        }
      }

      PopupWindow {
        id: tailscalePopup

        visible: tailscaleHover.screen !== null && tailscaleHover.screen === bar.screen && root.barVisible
        color: "transparent"
        implicitWidth: tailscalePanel.implicitWidth
        implicitHeight: tailscalePanel.implicitHeight
        anchor.window: bar
        // Below the address, but not past the edge of the screen
        anchor.rect.x: Math.min(barControls.x + tailscaleText.x, bar.width - implicitWidth - 6)
        anchor.rect.y: root.barHeight + 6

        readonly property bool held: visible && tailscalePanelHover.hovered
        onHeldChanged: tailscaleHover.panelHeld = held
        Component.onDestruction: if (held) tailscaleHover.panelHeld = false

        HoverHandler {
          id: tailscalePanelHover
        }

        TailscalePanel {
          id: tailscalePanel

          anchors.fill: parent
          tailscale: tailscaleData
          theme: root
          maximumHeight: (bar.screen?.height ?? 1080) - root.barHeight - 12
          onOpened: tailscaleHover.screen = null
        }
      }

      // Clock
      BarText {
        id: clockText

        anchors.centerIn: parent
        color: root.foreground
        text: Qt.formatDateTime(clock.date, "ddd d MMM yy HH:mm")
      }

      HoverTrigger {
        anchors.fill: clockText
        anchors.margins: -7 // up to the edges of the bar
        panel: calendarHover
        screen: bar.screen
      }

      PopupWindow {
        id: calendarPopup

        visible: calendarHover.screen !== null && calendarHover.screen === bar.screen && root.barVisible
        onVisibleChanged: {
          if (!visible) return;
          cpuHover.screen = null; // they can overlap
          calendarPanel.offset = 0; // rather than the month from the last time
        }
        color: "transparent"
        implicitWidth: calendarPanel.implicitWidth
        implicitHeight: calendarPanel.implicitHeight
        anchor.window: bar
        anchor.rect.x: Math.round((bar.width - implicitWidth) / 2)
        anchor.rect.y: root.barHeight + 6

        readonly property bool held: visible && calendarPanelHover.hovered
        onHeldChanged: calendarHover.panelHeld = held
        Component.onDestruction: if (held) calendarHover.panelHeld = false

        HoverHandler {
          id: calendarPanelHover
        }

        CalendarPanel {
          id: calendarPanel

          anchors.fill: parent
          today: clock.date
          theme: root
        }
      }

      // Drives
      UsageText {
        anchors.right: barControls.left
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        items: usage.drives
        availableWidth: barControls.x - 14 - (clockText.x + clockText.width) - 14
        foreground: root.foreground
        mutedColor: root.muted
        failedColor: root.failed
      }

      // Opens the control panel, all the way into the corner
      Item {
        id: controlCorner

        readonly property bool open: controlHover.screen !== null && controlHover.screen === bar.screen

        anchors.right: parent.right
        width: 46
        height: parent.height

        Text {
          anchors.centerIn: parent
          text: "\u{f062e}"
          color: controlCorner.open ? root.accent : root.foreground
          font.family: root.fontFamily
          font.pixelSize: 20
        }

        HoverTrigger {
          anchors.fill: parent
          panel: controlHover
          screen: bar.screen
        }
      }

      Row {
        id: barControls

        anchors.right: controlCorner.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        // The delay before a screenshot or recording: click to cancel
        CaptureCountdown {
          anchors.verticalCenter: parent.verticalCenter
          seconds: capture.countdown
          record: capture.countdownRecords
          color: root.accent
          onClicked: capture.cancelCountdown()
        }

        // The running recording: click to stop
        RecordingIndicator {
          anchors.verticalCenter: parent.verticalCenter
          since: capture.recordingSince
          foreground: root.foreground
          failedColor: root.failed
          onClicked: capture.stopRecording()
        }

        // Address on the local network: click to copy
        AddressText {
          anchors.verticalCenter: parent.verticalCenter
          label: "LAN"
          address: status.lanAddress
          compact: bar.compact
          foreground: root.foreground
          mutedColor: root.muted
          accent: root.accent
        }

        // Address on Tailscale: opens the panel with its computers
        AddressText {
          id: tailscaleText

          anchors.verticalCenter: parent.verticalCenter
          hasPanel: true
          label: bar.compact ? "TS" : "Tailscale"
          address: status.tailscaleAddress
          compact: bar.compact
          foreground: root.foreground
          mutedColor: root.muted
          accent: root.accent

          HoverTrigger {
            anchors.fill: parent
            anchors.margins: -7 // up to the texts next to it, and the edges of the bar
            panel: tailscaleHover
            screen: bar.screen
          }
        }

        // Volume: scroll to change, click to mute
        BarText {
          id: volume

          readonly property PwNodeAudio audio: root.sink?.audio ?? null

          anchors.verticalCenter: parent.verticalCenter
          visible: audio !== null
          color: audio?.muted ? root.muted : root.foreground
          text: audio?.muted ? "Muted" : `Vol ${Math.round((audio?.volume ?? 0) * 100)}%`

          MouseArea {
            anchors.fill: parent
            onClicked: volume.audio.muted = !volume.audio.muted
            onWheel: event => {
              // 0 when scrolling sideways. One notch of a normal wheel is 120;
              // touchpads and high-resolution wheels send smaller amounts.
              if (event.angleDelta.y === 0) return;
              const step = 0.05 * event.angleDelta.y / 120;
              volume.audio.volume = Math.max(0, Math.min(1, volume.audio.volume + step));
            }
          }
        }

        // Microphone: click to mute, or press Super+M (hypr/hyprland.lua)
        MicIndicator {
          anchors.verticalCenter: parent.verticalCenter
          audio: root.source?.audio ?? null
          foreground: root.foreground
          mutedColor: root.muted
        }

        // Tray: left click goes to the app, right click opens its menu
        Repeater {
          model: SystemTray.items.values.filter(item => !root.hiddenTrayApps.test(item.id))

          IconImage {
            id: trayItem

            required property SystemTrayItem modelData

            anchors.verticalCenter: parent?.verticalCenter
            implicitSize: 18
            source: modelData.icon

            QsMenuAnchor {
              id: menu
              menu: trayItem.modelData.menu
              anchor.item: trayItem
              anchor.edges: Edges.Bottom
              anchor.gravity: Edges.Bottom
            }

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              onClicked: event => {
                if (event.button === Qt.RightButton || trayItem.modelData.onlyMenu) {
                  if (trayItem.modelData.hasMenu) menu.open();
                } else {
                  root.openTrayApp(trayItem.modelData);
                }
              }
            }
          }
        }
      }
    }
  }
}
