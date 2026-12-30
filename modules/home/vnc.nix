# TigerVNC server, which shares the primary monitor while you are logged in. The
# firewall and password check are in hosts/nixos/remote-access.nix.
#
# Without the primary monitor it shares another one, and without any monitor the
# virtual screen that Hyprland adds. If that changes while you are connected, the
# connection closes; connect again.
#
# While you are connected, the workspaces of all monitors are on the shared one.
# They go back when you disconnect, and the session locks: the real monitors and
# keyboard work all the time, so it would otherwise stay open to anyone there.
#
# After a restart of the computer it works without logging in locally first: the
# session starts by itself, locked (hosts/nixos/autologin.nix).
#
# Connect with TigerVNC or RealVNC Viewer to <Tailscale address>:5900, and log in
# as yourself with the login password. The viewer shows the fingerprint of this machine's key;
# accept it only if it matches the one in: journalctl --user -u w0vncserver
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  tigervnc = pkgs.tigervnc.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../../pkgs/tigervnc/pointer-output.patch
      ../../pkgs/tigervnc/changing-screens.patch
      ../../pkgs/tigervnc/lost-connection.patch
    ];
  });

  # Runs after someone logs in over VNC, to make sure there is a screen to share.
  # Screens turn off again when idle (hypridle.nix).
  wake-screens = pkgs.writeShellApplication {
    name = "vnc-wake-screens";
    runtimeInputs = [
      osConfig.programs.hyprland.package
      pkgs.coreutils
    ];
    text = ''
      touch "$XDG_RUNTIME_DIR/vnc-connected" # for end-session

      screens() {
        [[ "$(timeout 2 hyprctl -j monitors | tr -d '[:space:]')" == *'"name"'* ]]
      }

      # Hyprland adds a virtual screen when the last monitor goes away, but not if
      # it started without one. Removing a temporary screen makes it do so.
      if ! screens; then
        timeout 2 hyprctl output create headless vnc-temporary
        timeout 2 hyprctl output remove vnc-temporary
        for _ in {1..20}; do
          sleep 0.1
          if screens; then break; fi
        done
      fi

      timeout 2 hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'
    '';
  };

  # vnc-workspaces gather|return
  # Moves all workspaces to the shared screen, and back to where they were.
  workspaces = pkgs.writeShellApplication {
    name = "vnc-workspaces";
    runtimeInputs = [
      osConfig.programs.hyprland.package
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      state="$XDG_RUNTIME_DIR/vnc-workspaces.json"

      ctl() { timeout 2 hyprctl "$@"; }
      move() { ctl dispatch "hl.dsp.workspace.move({ workspace = $1, monitor = \"$2\" })"; }
      show() { ctl dispatch "hl.dsp.focus({ workspace = $1 })"; }

      # Workspaces with an ID below 1 are special, such as the scratchpad, which
      # opens on any monitor
      current() {
        jq -n --argjson workspaces "$(ctl -j workspaces)" --argjson monitors "$(ctl -j monitors)" '{
          workspaces: [$workspaces[] | select(.id > 0) | { id, monitor }],
          shown: [$monitors | sort_by(.focused)[] | .activeWorkspace.id | select(. > 0)]
        }'
      }

      return_all() {
        [[ -s "$state" ]] || return 0
        # Only those that still exist, to monitors that are still there
        jq -r --argjson now "$(current)" --argjson monitors "$(ctl -j monitors)" '
          .workspaces[] | . as $old
          | select(any($monitors[]; .name == $old.monitor))
          | select(any($now.workspaces[]; .id == $old.id and .monitor != $old.monitor))
          | "\(.id) \(.monitor)"' "$state" |
          while read -r id monitor; do move "$id" "$monitor"; done
        jq -r --argjson now "$(current)" '
          .shown[] as $id | select(any($now.workspaces[]; .id == $id)) | $id' "$state" |
          while read -r id; do show "$id"; done
        rm -f "$state"
      }

      case "$1" in
        gather)
          return_all # left over if the server was killed
          shared="$W0VNCSERVER_SHARED_OUTPUT"
          [[ -n "$shared" ]] || exit 0
          current > "$state"
          jq -r --arg shared "$shared" \
            '.workspaces[] | select(.monitor != $shared) | .id' "$state" |
            while read -r id; do move "$id" "$shared"; done
          show "$(jq -r '.shown[-1]' "$state")"
          ;;
        return) return_all ;;
      esac
    '';
  };

  # Runs after the last client has left, and again when the server stops, in case
  # it crashed or was restarted while someone was connected.
  end-session = pkgs.writeShellApplication {
    name = "vnc-end-session";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.systemd
      workspaces
    ];
    text = ''
      connected="$XDG_RUNTIME_DIR/vnc-connected"
      [[ -e "$connected" ]] || exit 0
      loginctl lock-session
      rm -f "$connected"
      vnc-workspaces return
    '';
  };

  prepare-key = pkgs.writeShellApplication {
    name = "vnc-prepare-key";
    runtimeInputs = with pkgs; [
      coreutils
      openssl
      unixtools.xxd
    ];
    text = ''
      # Usage: vnc-prepare-key KEY.pem
      # Creates the server's key if there is none, and prints its fingerprint.
      key="$1"
      umask 077
      if [[ ! -s "$key" ]]; then
        openssl genrsa -out "$key.new" 3072
        mv -- "$key.new" "$key"
      fi

      # As VNC viewers calculate it: the first 8 bytes of the SHA-1 of the key
      # length in bits, the modulus, and the exponent padded to the same size.
      # The exponent is always 65537 (0x10001).
      modulus="$(openssl rsa -in "$key" -noout -modulus)"
      modulus="''${modulus#Modulus=}"
      digits="''${#modulus}"
      fingerprint="$(printf '%08x%s%0*x' "$((digits * 4))" "$modulus" "$digits" 65537 |
        xxd -r -p | sha1sum | cut -c 1-16)"
      echo "Key fingerprint: $(fold -w 2 <<< "$fingerprint" | paste -sd -)"
    '';
  };
in
{
  options.vnc.output = lib.mkOption {
    type = lib.types.str;
    example = "DP-1";
    description = "The monitor to share, if it is connected.";
  };

  config.systemd.user.services.w0vncserver = {
    Unit = {
      Description = "TigerVNC server for the desktop session";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
      # Exists while VNC is turned off in the bar (quickshell/SystemStatus.qml)
      ConditionPathExists = "!%S/remote-access/vnc.off";
    };
    # Don't add sandboxing such as NoNewPrivileges: it stops the setuid helper
    # that checks the password.
    Service = {
      Environment = [
        "W0VNCSERVER_OUTPUT=${config.vnc.output}"
        "W0VNCSERVER_START_COMMAND=${lib.getExe wake-screens}"
        "'W0VNCSERVER_SHARED_COMMAND=${lib.getExe workspaces} gather'"
        "W0VNCSERVER_STOP_COMMAND=${lib.getExe end-session}"
      ];
      ExecStartPre = "${lib.getExe prepare-key} %S/w0vncserver/rsa.pem";
      ExecStart = lib.concatStringsSep " " [
        (lib.getExe' tigervnc "w0vncserver")
        "-rfbport=5900"
        # The only method allowed: encrypts the whole connection and identifies
        # this machine by its key. The default allows unencrypted connections.
        "-SecurityTypes=RA2_256"
        "-RSAKey=%S/w0vncserver/rsa.pem"
        # A login name and password, instead of a VNC password of 8 characters
        "-RequireUsername"
        "-PlainUsers=${config.home.username}"
        "-PAMService=tigervnc"
      ];
      ExecStopPost = lib.getExe end-session;
      StateDirectory = "w0vncserver";
      StateDirectoryMode = "0700";
      # Also after a normal exit, which is how it ends when the screen goes away
      Restart = "always";
      RestartSec = 1;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
