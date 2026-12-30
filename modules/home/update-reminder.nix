# A reminder only; nothing updates by itself
{
  config,
  dotfiles,
  lib,
  pkgs,
  ...
}:

let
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
in
{
  imports = [ ./dotfiles.nix ];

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
