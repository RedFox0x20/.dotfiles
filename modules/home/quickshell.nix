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
  xdg.configFile."quickshell".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/quickshell";

  home.packages = [
    pkgs.ddcutil # monitor brightness, see modules/nixos/monitor-brightness.nix
    pkgs.inter
    pkgs.nerd-fonts.jetbrains-mono # the icons of the power menu
  ];
}
