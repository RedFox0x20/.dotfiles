# The system side of Hyprland: package, session, portals and lock screen. The user
# side is in modules/home/hyprland.nix.
{
  # UWSM starts graphical-session.target, which the user
  # services in modules/home depend on.
  programs.hyprland = {
    enable = true;
    withUWSM = true;
    xwayland.enable = true;
  };

  # Lets hyprlock check the password. It also unlocks the keyring, which the
  # automatic login can't do.
  security.pam.services.hyprlock.enableGnomeKeyring = true;
}
