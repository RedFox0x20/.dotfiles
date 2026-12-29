# Background services for the desktop session
{
  config,
  dotfiles,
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

  update-reminder = pkgs.writeShellApplication {
    name = "update-reminder";
    runtimeInputs = with pkgs; [
      coreutils
      jq
      libnotify
    ];
    text = ''
      # Usage: update-reminder [flake.lock]
      lock="''${1:-${dotfiles}/flake.lock}"
      updated="$(jq '.nodes.nixpkgs.locked.lastModified' "$lock")"
      days=$((($(date +%s) - updated) / 86400))
      if ((days > 14)); then
        # Stays until dismissed, as this often runs at midnight
        notify-send --expire-time=0 "System updates" "Packages are $days days old. Run: update"
      fi
    '';
  };

  hyprctl = lib.getExe' osConfig.programs.hyprland.package "hyprctl";
  screen = action: "${hyprctl} dispatch 'hl.dsp.dpms({ action = \"${action}\" })'";
in
{
  # Screen lock. The password check needs security.pam.services.hyprlock on the
  # system side (hosts/nixos).
  programs.hyprlock = {
    enable = true;
    settings = {
      general.hide_cursor = true;
      background = [ { color = "rgb(16, 18, 24)"; } ];
      label = [
        {
          text = "$TIME";
          font_size = 72;
          color = "rgb(230, 232, 238)";
          position = "0, 140";
          halign = "center";
          valign = "center";
        }
      ];
      input-field = [
        {
          size = "320, 52";
          outline_thickness = 2;
          inner_color = "rgb(30, 33, 42)";
          outer_color = "rgb(80, 86, 104)";
          font_color = "rgb(230, 232, 238)";
          placeholder_text = "Password";
          position = "0, -20";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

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

  services.mako = {
    enable = true;
    settings = {
      anchor = "bottom-right";
      default-timeout = 6000;
      border-radius = 8;
      background-color = "#1e212a";
      border-color = "#505668";
      text-color = "#e6e8ee";
    };
  };

  services.cliphist.enable = true;
  services.hyprpolkitagent.enable = true;

  # Tray icons, shown by the Quickshell bar
  services.blueman-applet.enable = true;
  services.tailscale-systray.enable = true;
  services.udiskie.enable = true;
  # Not before the first unlock after an automatic login, so that nobody can have
  # a USB drive mounted by restarting the computer. hosts/nixos/autologin.nix
  # starts it then.
  systemd.user.services.udiskie.Unit.ConditionPathExists = "!%t/autologin";

  # A reminder only; nothing updates by itself.
  systemd.user.services.update-reminder = {
    Unit = {
      Description = "Remind about system updates";
      After = [ config.wayland.systemd.target ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe update-reminder;
    };
  };
  systemd.user.timers.update-reminder = {
    Unit = {
      Description = "Daily check for old packages";
      PartOf = [ config.wayland.systemd.target ];
    };
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
