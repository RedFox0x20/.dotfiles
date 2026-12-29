# TigerVNC server, which shares the primary monitor while you are logged in. The
# firewall and password check are in hosts/nixos/remote-access.nix.
#
# Connect with TigerVNC or RealVNC Viewer to <address>:5900, and log in as red
# with the login password. The viewer shows the fingerprint of this machine's key;
# accept it only if it matches the one in: journalctl --user -u w0vncserver
{
  config,
  lib,
  pkgs,
  ...
}:

let
  tigervnc = pkgs.tigervnc.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../../pkgs/tigervnc-pointer-output.patch ];
  });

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
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
