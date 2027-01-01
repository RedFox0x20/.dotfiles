# Screenshots and screen recordings. The interface is quickshell/Capture.qml, which
# runs these commands. The key bindings are in hypr/hyprland.lua, and the system side
# of the recorder is in modules/nixos/gpu-screen-recorder.nix.
{ config, pkgs, ... }:

let
  quickshell = config.programs.quickshell.package;

  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [
      coreutils
      grim
      libnotify
      quickshell
      wl-clipboard
    ];
    text = ''
      # Usage: screenshot                    choose in the interface
      #        screenshot screen             all monitors
      #        screenshot monitor NAME
      #        screenshot region "X,Y WxH"
      case "''${1:-}" in
        "") exec qs ipc call capture open ;;
        screen) options=() ;;
        monitor) options=(-o "$2") ;;
        region) options=(-g "$2") ;;
        *) echo "unknown argument '$1'" >&2 && exit 1 ;;
      esac

      dir="$HOME/Pictures/Screenshots"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      grim "''${options[@]}" "$file"
      # Lights up what is in the picture. In one argument, as a region can start with a minus.
      qs ipc call capture flash "$*" || true
      wl-copy --type image/png < "$file"
      notify-send --icon "$file" "Screenshot saved and copied" "$file"
    '';
  };

  screen-record = pkgs.writeShellApplication {
    name = "screen-record";
    runtimeInputs = with pkgs; [
      coreutils
      gpu-screen-recorder
      libnotify
      quickshell
      systemd
    ];
    text = ''
      # Usage: screen-record start monitor NAME [sound] [microphone]
      #        screen-record start region "X,Y WxH" [sound] [microphone]
      #        screen-record stop
      unit=screen-recording.service

      # Shows or hides the recording in the bar
      refresh() { qs ipc call capture refresh || true; }

      start() {
        if systemctl --user --quiet is-active "$unit"; then
          echo "already recording" >&2
          exit 1
        fi

        case "$1" in
          monitor) source=(-w "$2") ;;
          region)
            [[ "$2" =~ ^(-?[0-9]+),(-?[0-9]+)\ ([0-9]+)x([0-9]+)$ ]] || { echo "bad region '$2'" >&2 && exit 1; }
            source=(-w "''${BASH_REMATCH[3]}x''${BASH_REMATCH[4]}+''${BASH_REMATCH[1]}+''${BASH_REMATCH[2]}")
            ;;
          *) echo "unknown argument '$1'" >&2 && exit 1 ;;
        esac
        shift 2

        audio=""
        for option in "$@"; do
          case "$option" in
            sound) audio+="''${audio:+|}default_output" ;;
            microphone) audio+="''${audio:+|}default_input" ;;
            *) echo "unknown argument '$option'" >&2 && exit 1 ;;
          esac
        done

        dir="$HOME/Videos/Recordings"
        mkdir -p "$dir"
        file="$dir/$(date +%Y-%m-%d_%H-%M-%S).mp4"

        # A service, so that it goes on when Quickshell restarts, and is saved when
        # the session ends. The recorder saves the video on SIGINT.
        systemd-run --user --quiet --collect --unit="$unit" --description="Screen recording" \
          --property=KillMode=mixed --property=KillSignal=SIGINT --property=TimeoutStopSec=60 \
          --property="ExecStopPost=$(realpath "$0") finished $file" \
          "$(command -v gpu-screen-recorder)" "''${source[@]}" ''${audio:+-a "$audio"} -f 60 -v no -o "$file"
        refresh
      }

      # Run by systemd, which sets SERVICE_RESULT
      finished() {
        refresh
        if [[ "$SERVICE_RESULT" == success && -s "$1" ]]; then
          notify-send "Recording saved" "$1"
        else
          notify-send --urgency=critical "Recording failed" "See: journalctl --user -u $unit"
        fi
      }

      case "''${1:-}" in
        start) start "''${@:2}" ;;
        stop) systemctl --user stop "$unit" ;;
        finished) finished "$2" ;;
        *) echo "expected start or stop" >&2 && exit 1 ;;
      esac
    '';
  };
in
{
  home.packages = [
    screenshot
    screen-record
  ];
}
