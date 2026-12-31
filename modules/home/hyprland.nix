# The user side of Hyprland. The system side is in modules/nixos/hyprland.nix.
{
  config,
  dotfiles,
  osConfig,
  pkgs,
  ...
}:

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
    pkgs.playerctl
    pkgs.xrandr # sets the X11 primary monitor
  ];

  # Asks for the password when a program needs root
  services.hyprpolkitagent.enable = true;
  # The agent only registers with polkit when it starts. `nr` restarts polkit when
  # the system packages change, so restart the agent too, or nothing can ask for root.
  systemd.user.services.hyprpolkitagent.Unit.X-Restart-Triggers = [
    "${osConfig.systemd.units."polkit.service".unit}"
  ];
}
