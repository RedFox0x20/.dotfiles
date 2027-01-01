# TigerVNC server, which shares the monitor that the cursor is on while you are
# logged in. The firewall and password check are in hosts/nixos/remote-access.nix.
#
# To go to another monitor, push the pointer against the edge where that monitor
# is, as at the computer itself. The picture also follows when the cursor moves
# there in another way, such as with a keyboard shortcut. Its size changes with
# the monitor, so let the viewer scale it to the window.
#
# Without any monitor it shares the virtual screen that Hyprland adds. If the
# monitor shown goes away while you are connected, the connection closes; connect
# again.
#
# The session locks when you disconnect: the real monitors and keyboard work all
# the time, so it would otherwise stay open to anyone there.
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
      ../../pkgs/tigervnc/follow-pointer.patch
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

  # Prints the name of the monitor that the cursor is on, now and each time it
  # changes. Hyprland focuses the monitor under the cursor, and moves the cursor
  # along when the focus goes to another monitor.
  follow-cursor = pkgs.writers.writePython3Bin "vnc-follow-cursor" { } ''
    import json
    import os
    import socket

    directory = os.path.join(
        os.environ["XDG_RUNTIME_DIR"],
        "hypr",
        os.environ["HYPRLAND_INSTANCE_SIGNATURE"],
    )


    def connect(name):
        connection = socket.socket(socket.AF_UNIX)
        connection.connect(os.path.join(directory, name))
        return connection


    # Before asking for the current monitor, to not miss a change in between
    events = connect(".socket2.sock").makefile(errors="replace")

    with connect(".socket.sock") as request:
        request.sendall(b"j/monitors")
        for monitor in json.load(request.makefile()):
            if monitor["focused"]:
                print(monitor["name"], flush=True)

    for line in events:
        event, _, data = line.rstrip("\n").partition(">>")
        if event == "focusedmon":  # data: monitor,workspace
            print(data.split(",")[0], flush=True)
  '';

  # Runs after the last client has left, and again when the server stops, in case
  # it crashed or was restarted while someone was connected.
  end-session = pkgs.writeShellApplication {
    name = "vnc-end-session";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.systemd
    ];
    text = ''
      connected="$XDG_RUNTIME_DIR/vnc-connected"
      [[ -e "$connected" ]] || exit 0
      loginctl lock-session
      rm -f "$connected"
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
    description = "The monitor to share until it is known where the cursor is.";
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
        "W0VNCSERVER_FOLLOW_COMMAND=${lib.getExe follow-cursor}"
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
