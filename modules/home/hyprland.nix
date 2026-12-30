# The user side of Hyprland. The system side is in modules/nixos/hyprland.nix.
{
  config,
  dotfiles,
  pkgs,
  ...
}:

let
  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [
      coreutils
      grim
      libnotify
      slurp
      wl-clipboard
    ];
    text = ''
      # Usage: screenshot area|screen
      dir="$HOME/Pictures/Screenshots"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      if [[ "''${1:-area}" == area ]]; then
        # Escape cancels the selection
        region="$(slurp)" || exit 0
        grim -g "$region" "$file"
      else
        grim "$file"
      fi

      wl-copy --type image/png < "$file"
      notify-send --icon "$file" "Screenshot saved and copied" "$file"
    '';
  };
in
{
  imports = [ ./dotfiles.nix ];

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    # NixOS installs Hyprland and its portal, and UWSM runs the session.
    # With UWSM, systemd.enable would end the session right after login.
    package = null;
    portalPackage = null;
    systemd.enable = false;
    # Loaded from the repository, so edits apply as soon as you save.
    extraConfig = ''require("${dotfiles}/hypr/hyprland.lua")'';
  };

  # Gives the UWSM session the variables set by home-manager
  xdg.configFile."uwsm/env".source =
    "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh";

  # Used by the key bindings in hypr/hyprland.lua
  home.packages = [
    pkgs.brightnessctl
    pkgs.playerctl
    pkgs.xrandr # sets the X11 primary monitor
    screenshot
  ];

  services.hyprpolkitagent.enable = true;
}
