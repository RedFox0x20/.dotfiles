# Keyring for the passwords of apps, unlocked at login
{
  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = false; # home/red/keys.nix runs ssh-agent
  security.pam.services.greetd.enableGnomeKeyring = true;
}
