# Locks the session and turns off the screens when idle
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  # What hypridle runs when the session is locked. Don't run it directly: lock
  # with "loginctl lock-session", as Super+L, the power menu, idle and sleep do.
  lock-session = pkgs.writeShellApplication {
    name = "lock-session";
    runtimeInputs = with pkgs; [
      coreutils
      gnupg
      openssh
      procps
    ];
    text = ''
      # Forget unlocked keys. In the background, so nothing can delay the lock.
      (
        export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/${config.services.ssh-agent.socket}"
        timeout 5 ssh-add -q -D || true
        timeout 5 gpgconf --reload gpg-agent || true
      ) &> /dev/null &

      if ! pgrep -u "$UID" -x hyprlock > /dev/null; then
        exec ${lib.getExe config.programs.hyprlock.package}
      fi
    '';
  };

  hyprctl = lib.getExe' osConfig.programs.hyprland.package "hyprctl";
  screen = action: "${hyprctl} dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
in
{
  imports = [ ./hyprlock.nix ];

  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = lib.getExe lock-session;
        before_sleep_cmd = "${lib.getExe' pkgs.systemd "loginctl"} lock-session";
        after_sleep_cmd = screen "on";
        # Sleep waits until the screen is locked. The default only does that when
        # it finds "hyprlock" in lock_cmd.
        inhibit_sleep = 3;
      };
      listener = [
        {
          timeout = 600;
          on-timeout = "${lib.getExe' pkgs.systemd "loginctl"} lock-session";
        }
        {
          timeout = 660;
          on-timeout = screen "off";
          on-resume = screen "on";
        }
      ];
    };
  };
}
