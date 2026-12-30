# Logs in once after starting the computer, so that VNC works without anyone at
# the keyboard. Hyprland itself starts locked: before it shows a screen or
# handles a key, and whether or not the lock screen works. Without a working lock
# screen the session ends, which leaves the normal login.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Started by Hyprland. Nothing here can unlock the session except hyprlock.
  lock-autologin = pkgs.writeShellApplication {
    name = "lock-autologin";
    runtimeInputs = [
      config.home-manager.users.red.programs.hyprlock.package
      config.programs.hyprland.package
      config.programs.uwsm.package
      pkgs.coreutils
      pkgs.systemd
    ];
    text = ''
      # Asks until there is a clear answer, as Hyprland can be slow to respond
      locked() {
        local answer
        while true; do
          answer="$(timeout 2 hyprctl locked || true)"
          case "$answer" in
            true) return 0 ;;
            false) return 1 ;;
          esac
          sleep 0.5
        done
      }

      for _ in {1..5}; do
        hyprlock || true
        if ! locked; then
          rm -f "$XDG_RUNTIME_DIR/autologin"
          # Skipped at login while that file existed (modules/home/udiskie.nix)
          systemctl --user --no-block start udiskie.service
          exit 0
        fi
        sleep 1
      done

      echo "The lock screen does not work, ending the session" >&2
      exec uwsm stop
    '';
  };
in
{
  services.greetd.settings.initial_session = {
    user = "red";
    command = pkgs.writeShellScript "autologin" ''
      set -eu
      # Exists until the first unlock. The apps in home/red/autostart.nix wait for
      # that. Also removed when the session ends, so the next login isn't affected.
      marker="$XDG_RUNTIME_DIR/autologin"
      trap '${pkgs.coreutils}/bin/rm -f "$marker"' EXIT
      ${pkgs.coreutils}/bin/touch "$marker"
      # Hyprland gets what follows the second "--"
      uwsm start -e -D Hyprland -- hyprland.desktop -- --locked-cmd ${lib.getExe lock-autologin}
    '';
  };
}
