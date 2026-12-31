# Mounts USB drives. The bar hides its tray icon (quickshell/shell.qml).
{
  services.udiskie.enable = true;
  # Not before the first unlock after an automatic login, so that nobody can have
  # a USB drive mounted by restarting the computer. hosts/nixos/autologin.nix
  # starts it then.
  systemd.user.services.udiskie.Unit.ConditionPathExists = "!%t/autologin";
}
