# The bar, control panel and power menu
{
  config,
  dotfiles,
  pkgs,
  ...
}:

{
  imports = [ ./dotfiles.nix ];

  # Linked to the repository for live editing
  programs.quickshell = {
    enable = true;
    systemd.enable = true;
  };
  systemd.user.services.quickshell = {
    # Stop with the session. Otherwise the bar restarts without a compositor
    # during logout, and reaches the start limit before the next login.
    Unit.PartOf = [ config.wayland.systemd.target ];
    # Slow enough to stay below the start limit if the compositor crashes
    Service.RestartSec = 3;
  };
  xdg.configFile."quickshell".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/quickshell";

  home.packages = [
    pkgs.ddcutil # monitor brightness, see modules/nixos/monitor-brightness.nix
    pkgs.inter
    pkgs.nerd-fonts.jetbrains-mono # the icons of the power menu
  ];
}
