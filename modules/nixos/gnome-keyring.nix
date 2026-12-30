# Keyring for the passwords of apps, unlocked at login
{
  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = false; # Key Manager does this (home/red/keys.nix)
  security.pam.services.greetd.enableGnomeKeyring = true;
}
