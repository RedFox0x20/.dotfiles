// Renders the power menu, the screenshot interface or part of the bar to an image, without showing a window. Used by scripts/preview.sh; the bar doesn't load this file.
import Quickshell
import QtQuick

ShellRoot {
  id: root

  readonly property string view: Quickshell.env("PREVIEW_VIEW") ?? "power-menu"
  readonly property var services: [
    { id: "ssh", label: "SSH", name: "SSH server", state: "inactive" },
    { id: "vnc", label: "VNC", name: "VNC server", state: "failed" },
    { id: "ssh-agent", label: "SSH agent", name: "SSH agent", state: "active", provider: "Key Manager" },
    { id: "gpg-agent", label: "GPG agent", name: "GPG agent", state: "active", provider: "GnuPG (when needed)" }
  ]

  FloatingWindow {
    implicitWidth: 960
    implicitHeight: 540

    PowerMenu {
      id: menu

      visible: root.view === "power-menu"
      anchors.fill: parent
      fontFamily: "JetBrainsMono Nerd Font"
      background: "#1e212a"
      foreground: "#e6e8ee"
      muted: "#8b91a3"
      accent: "#ff8cc6"
      current: Number(Quickshell.env("PREVIEW_SELECTED") ?? 0)
    }

    // With made-up windows, on a single monitor
    Rectangle {
      id: capture

      readonly property string shownState: Quickshell.env("PREVIEW_SELECTED") ?? ""

      visible: root.view === "capture"
      width: 1600
      height: 900
      color: "#000000"

      CaptureSession {
        id: captureSession

        monitors: [{ name: "DP-1", x: 0, y: 0, width: 1600, height: 900 }]
        windows: [
          { x: 22, y: 54, width: 900, height: 824 },
          { x: 938, y: 54, width: 640, height: 824 }
        ]
        recording: capture.shownState === "recording"
        action: ["record", "recording"].includes(capture.shownState) ? "record" : "screenshot"
        target: ["window", "monitor", "screen"].includes(capture.shownState) ? capture.shownState : "region"
        delay: capture.shownState === "delay" ? 5 : 0
        dragStart: capture.shownState === "drag" ? { x: 300, y: 200 } : null
      }

      Repeater {
        model: captureSession.windows

        Rectangle {
          required property var modelData

          x: modelData.x
          y: modelData.y
          width: modelData.width
          height: modelData.height
          radius: 10
          color: "#4a5a78"
        }
      }

      CaptureCountdown {
        x: 1240
        y: 6
        seconds: captureSession.delay
        record: false
        color: "#ff8cc6"
      }

      RecordingIndicator {
        x: 1400
        y: 6
        since: Date.now() / 1000 - 3725
        foreground: "#e6e8ee"
        failedColor: "#ff6b6b"
      }

      CaptureArea {
        visible: ["countdown", "flash"].includes(capture.shownState)
        anchors.fill: parent
        area: captureSession.windows[0]
        originX: 0
        originY: 0
        background: "#1e212a"
        foreground: "#e6e8ee"
        accent: "#ff8cc6"
        seconds: capture.shownState === "countdown" ? 3 : 0
      }

      CaptureOverlay {
        visible: !["countdown", "flash"].includes(capture.shownState)
        anchors.fill: parent
        session: captureSession
        originX: 0
        originY: 0
        showToolbar: true
        fontFamily: "JetBrainsMono Nerd Font"
        background: "#1e212a"
        foreground: "#e6e8ee"
        muted: "#8b91a3"
        accent: "#ff8cc6"
        failed: "#ff6b6b"
      }
    }

    Rectangle {
      id: mic

      visible: root.view === "mic"
      width: 240
      height: 32
      color: "#000000"

      Row {
        anchors.centerIn: parent
        spacing: 14

        Repeater {
          model: [false, true]

          MicIndicator {
            required property bool modelData

            audio: ({ muted: modelData })
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
          }
        }
      }
    }

    Rectangle {
      id: services

      visible: root.view === "services"
      width: 480
      height: 250
      color: "#000000"

      Rectangle {
        width: parent.width
        height: 32
        color: "#000000"

        Rectangle {
          anchors.bottom: parent.bottom
          width: parent.width
          height: 2
          color: "#ff8cc6"
        }

        ServiceIndicators {
          id: serviceIndicators

          x: 12
          anchors.verticalCenter: parent.verticalCenter
          services: root.services
          foreground: "#e6e8ee"
          mutedColor: "#8b91a3"
          accent: "#ff8cc6"
          failedColor: "#ff6b6b"
        }
      }

      ServicePanel {
        x: 12
        y: 40
        width: Math.round(serviceIndicators.width)
        services: root.services
        busy: ""
        background: "#1e212a"
        foreground: "#e6e8ee"
        mutedColor: "#8b91a3"
        accent: "#ff8cc6"
        failedColor: "#ff6b6b"
      }
    }

    Rectangle {
      id: usage

      readonly property var items: [
        { label: "CPU", usage: 7, temperature: 60, hot: 90 },
        { label: "GPU", usage: 100, temperature: 88, hot: 85 },
        { label: "RAM", usage: 30, used: 9.4 * 1024 ** 3, total: 31.3 * 1024 ** 3, full: 90 },
        { label: "VRAM", usage: 91, used: 10.9 * 1024 ** 3, total: 12 * 1024 ** 3, full: 90 },
        { label: "/", usage: 93, full: 90 },
        { label: "Holiday <photos> 2026", usage: 57, full: 90 }
      ]

      visible: root.view === "usage"
      width: 850
      height: 96
      color: "#000000"

      Column {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Enough room, without temperatures, and too little room
        Repeater {
          model: [820, 680, 300]

          UsageText {
            required property int modelData

            items: usage.items
            availableWidth: modelData
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
            failedColor: "#ff6b6b"
          }
        }
      }
    }

    // The right half of the bar on a 1920 pixel wide monitor, connected and not, and
    // with the full addresses of wider monitors, which leave too little room here
    Rectangle {
      id: addresses

      visible: root.view === "addresses"
      width: 960
      height: 96
      color: "#000000"

      Repeater {
        model: [{ address: "192.0.2.10", compact: true }, { address: "", compact: true }, { address: "192.0.2.10", compact: false }]

        Item {
          id: half

          required property int index
          required property var modelData

          y: index * 32
          width: parent.width
          height: 32

          BarText {
            id: clockText
            x: -width / 2 // centered on the monitor
            anchors.verticalCenter: parent.verticalCenter
            color: "#e6e8ee"
            text: "Wed 30 Dec 26 22:58"
          }

          UsageText {
            anchors.right: controls.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            items: ["/", "/home", "/mnt/steam", "Backup"].map(name => ({ label: name, usage: 57, full: 90 }))
            availableWidth: controls.x - 14 - (clockText.x + clockText.width) - 14
            foreground: "#e6e8ee"
            mutedColor: "#8b91a3"
            failedColor: "#ff6b6b"
          }

          Row {
            id: controls

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            Repeater {
              model: ["LAN", "TS"]

              AddressText {
                required property string modelData

                label: modelData
                address: half.modelData.address
                compact: half.modelData.compact
                foreground: "#e6e8ee"
                mutedColor: "#8b91a3"
                accent: "#ff8cc6"
              }
            }

            BarText {
              color: "#e6e8ee"
              text: "Vol 100%"
            }

            MicIndicator {
              anchors.verticalCenter: parent.verticalCenter
              audio: ({ muted: false })
              foreground: "#e6e8ee"
              mutedColor: "#8b91a3"
            }

            // In place of the tray
            Repeater {
              model: 5

              Rectangle {
                anchors.verticalCenter: parent?.verticalCenter
                width: 18
                height: 18
                radius: 4
                color: "#4a5a78"
              }
            }
          }
        }
      }
    }

    // With made-up values. PREVIEW_SELECTED is the unfolded part.
    ControlPanel {
      id: controlPanel

      visible: root.view === "controls"
      width: implicitWidth
      height: implicitHeight
      theme: QtObject {
        readonly property color background: "#1e212a"
        readonly property color foreground: "#e6e8ee"
        readonly property color muted: "#8b91a3"
        readonly property color accent: "#ff8cc6"
        readonly property color failed: "#ff6b6b"
        readonly property string fontFamily: "JetBrainsMono Nerd Font"
      }
      tailscale: tailscalePanel.tailscale
      controls: QtObject {
        readonly property string selected: Quickshell.env("PREVIEW_SELECTED") ?? ""
        readonly property string section: selected === "password" ? "wifi" : selected === "off" ? "" : selected
        readonly property bool on: selected !== "off"

        readonly property var wifi: ({ available: true, enabled: on, network: "Home" })
        property string askPassword: selected === "password" ? "Café <guest>" : ""
        readonly property string wifiError: selected === "password" ? "Could not connect to Café <guest>" : ""
        readonly property var networks: [
          { name: "Home", signal: 4, connected: true, known: true, secured: true },
          { name: "A network with quite a long name", signal: 3, known: true, secured: true },
          { name: "Café <guest>", signal: 2, secured: true },
          { name: "Station", signal: 1, secured: false }
        ]
        readonly property var bluetooth: ({ available: true, enabled: on, discovering: false, connected: ["Headphones"] })
        readonly property var bluetoothDevices: [
          { id: "1", name: "Headphones", connected: true, paired: true, battery: 80 },
          { id: "2", name: "Controller", paired: true },
          { id: "3", name: "Speaker", paired: false }
        ]
        readonly property var output: ({ available: true, name: "Speakers with a long name, Analogue Stereo Output", volume: 0.65, muted: false })
        readonly property var input: ({ available: true, name: "Microphone", volume: 1, muted: !on })
        readonly property var outputs: [{ id: 1, name: "Speakers", current: true }, { id: 2, name: "HDMI" }]
        readonly property var inputs: [{ id: 3, name: "Microphone", current: true }]
        readonly property var monitors: on
          ? [{ bus: 1, name: "DP-1", brightness: 70 }, { bus: 2, name: "HDMI-A-1", brightness: 0 }] : []
        readonly property string brightnessError: "No monitor allows it"
        readonly property var drives: [
          { name: "/", path: "/", usage: 78, size: 465e9, free: 99e9 },
          { name: "/steam", path: "/steam", usage: 93, size: 3.9e12, free: 0.2e12 }
        ]
      }
    }

    CpuPanel {
      id: cpu

      visible: root.view === "cpu"
      cpu: ({
        usage: 38,
        temperature: 73,
        cores: [[100, 4], [62, 31], [9, 0], [100, 100], [0, 0], [45, 12]].map(threads =>
          ({ usage: Math.round((threads[0] + threads[1]) / 2), threads: threads }))
      })
      hot: 90
      background: "#1e212a"
      foreground: "#e6e8ee"
      mutedColor: "#8b91a3"
      accent: "#ff8cc6"
      failedColor: "#ff6b6b"
    }

    // On a fixed day. PREVIEW_SELECTED is how many months to go forward, or back if negative.
    CalendarPanel {
      id: calendar

      visible: root.view === "calendar"
      width: implicitWidth
      height: implicitHeight
      theme: controlPanel.theme
      today: new Date(2026, 11, 31)
      offset: Number(Quickshell.env("PREVIEW_SELECTED") ?? 0)
    }

    // With made-up hosts. PREVIEW_SELECTED can be off or exit.
    TailscalePanel {
      id: tailscalePanel

      visible: root.view === "tailscale"
      width: implicitWidth
      height: implicitHeight
      theme: controlPanel.theme
      tailscale: QtObject {
        readonly property string selected: Quickshell.env("PREVIEW_SELECTED") ?? ""
        readonly property bool on: selected !== "off"
        readonly property bool busy: false
        readonly property bool canSwitch: true
        readonly property string summary: !on ? "Off" : selected === "exit" ? "Internet through laptop" : "5 devices online"
        readonly property var hosts: [
          { name: "desktop", address: "100.64.0.1", self: true, online: true, offersExit: true },
          { name: "a-server-with-quite-a-long-name", address: "100.64.0.2", online: true, offersExit: true },
          { name: "laptop", address: "100.64.0.3", online: true, offersExit: true, isExit: selected === "exit" },
          { name: "new", address: "100.64.0.4", online: true },
          { name: "phone", address: "100.64.0.5", online: true },
          { name: "old-laptop", address: "100.64.0.6", online: false, offersExit: true, lastSeen: "2026-12-30T22:58:00Z" },
          { name: "tablet", address: "100.64.0.7", online: false, lastSeen: "" }
        ]
        readonly property var services: ({
          "100.64.0.2": ["SSH", "RDP", "VNC", "Files", "Web"].map(label => ({ label: label })),
          "100.64.0.3": [{ label: "SSH" }],
          "100.64.0.5": []
        })
      }
    }

    Timer {
      interval: 300
      running: true
      onTriggered: {
        // Not earlier, as Qt first reports a pointer in the corner
        captureSession.pointer = { x: 1100, y: 640 };
        const item = { capture: capture, mic: mic, services: services, usage: usage, addresses: addresses, controls: controlPanel, cpu: cpu, calendar: calendar, tailscale: tailscalePanel }[root.view] ?? menu;
        item.grabToImage(result => {
          const saved = result.saveToFile(Quickshell.env("PREVIEW_OUTPUT"));
          console.log(saved ? "Preview saved" : "Could not save the preview");
          Qt.quit();
        });
      }
    }
  }
}
