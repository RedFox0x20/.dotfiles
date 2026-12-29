# TigerVNC server, which shares the primary monitor while you are logged in. The
# firewall and password check are in hosts/nixos/remote-access.nix.
#
# Without the primary monitor it shares another one, and without any monitor the
# virtual screen that Hyprland adds. If that changes while you are connected, the
# connection closes; connect again.
#
# Connect with TigerVNC or RealVNC Viewer to <address>:5900, and log in as red
# with the login password. The viewer shows the fingerprint of this machine's key;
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
      ../../pkgs/tigervnc-pointer-output.patch
      ../../pkgs/tigervnc-changing-screens.patch
    ];
  });

  # Runs after someone logs in over VNC, to make sure there is a screen to share.
  # Screens turn off again when idle (services.nix).
  wake-screens = pkgs.writeShellApplication {
    name = "vnc-wake-screens";
    runtimeInputs = [
      osConfig.programs.hyprland.package
      pkgs.coreutils
    ];
    text = ''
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
  systemd.user.services.w0vncserver = {
    Unit = {
      Description = "TigerVNC server for the desktop session";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    # Don't add sandboxing such as NoNewPrivileges: it stops the setuid helper
    # that checks the password.
    Service = {
      Environment = [
        "W0VNCSERVER_OUTPUT=DP-1" # primaryMonitor in hypr/hyprland.lua
        "W0VNCSERVER_START_COMMAND=${lib.getExe wake-screens}"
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
        "-PlainUsers=red"
        "-PAMService=tigervnc"
      ];
      StateDirectory = "w0vncserver";
      StateDirectoryMode = "0700";
      # Also after a normal exit, which is how it ends when the screen goes away
      Restart = "always";
      RestartSec = 1;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
