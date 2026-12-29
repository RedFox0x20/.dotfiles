# Apps opened once at login. Add or remove a line, then run `nr`.
# Leave the "open at startup" settings inside the apps off.
# The workspace or monitor each app opens on is set at the end of hypr/hyprland.lua.
# After an automatic login they wait until you unlock the session, as the keyring
# is locked until then (hosts/nixos/autologin.nix).
{ lib, pkgs, ... }:

let
  autostart = {
    # name = "command";
    brave = "brave";
    discord = "discord";
    steam = "steam"; # "steam -silent" starts in the tray
  };
in
{
  xdg.configFile = lib.mapAttrs' (
    name: command:
    lib.nameValuePair "autostart/${name}.desktop" {
      # systemd skips entries whose program it can't find in its own, minimal
      # PATH, so Exec is a full path to a script that uses the session's PATH.
      text = ''
        [Desktop Entry]
        Type=Application
        Name=${name}
        Exec=${pkgs.writeShellScript "autostart-${name}" ''
          while [[ -e "$XDG_RUNTIME_DIR/autologin" ]]; do sleep 1; done
          exec ${command}
        ''}
      '';
    }
  ) autostart;
}
