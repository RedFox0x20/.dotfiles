# Git identity, SSH and GPG.
#
# Keys are declared here and created by running `setup-keys` once. Nix never
# creates, replaces or reads them: a rebuild can't ask for a password, and
# everything in the Nix store is world-readable.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  identity = {
    name = "RedFox0x20";
    email = "redfox0x20@gmail.com";
    sshKey = "${config.home.homeDirectory}/.ssh/id_github";
    sshKeyType = "ed25519";
    gpgKey = "CDA9E1ED9F4AA619";
  };

  # Unlocked keys are forgotten after this long, and whenever the screen locks
  # (see services.nix).
  unlockedSeconds = 4 * 60 * 60;

  setup-keys = pkgs.writeShellApplication {
    name = "setup-keys";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnugrep
      gnupg
      openssh
    ];
    runtimeEnv = {
      SETUP_EMAIL = identity.email;
      SETUP_SSH_KEY = identity.sshKey;
      SETUP_SSH_KEY_TYPE = identity.sshKeyType;
      SETUP_GPG_KEY = identity.gpgKey;
    };
    text = lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile ../../scripts/setup-keys.sh);
  };

  # A dialog on the desktop, otherwise a prompt in the terminal
  pinentry = pkgs.writeShellApplication {
    name = "pinentry";
    runtimeEnv = {
      PINENTRY_DIALOG = lib.getExe' pkgs.pinentry-gnome3 "pinentry-gnome3";
      # Unlike pinentry-curses, works on unknown terminal types and any window size
      PINENTRY_TERMINAL = lib.getExe' pkgs.pinentry-tty "pinentry-tty";
    };
    text = builtins.readFile ../../scripts/pinentry.sh;
  };

  ssh-askpass = pkgs.writeShellApplication {
    name = "ssh-askpass";
    runtimeInputs = with pkgs; [
      gnugrep
      gnused
      libnotify
    ];
    runtimeEnv.PINENTRY = lib.getExe pinentry;
    text = builtins.readFile ../../scripts/ssh-askpass.sh;
  };
in
{
  home.packages = [ setup-keys ];

  programs.git = {
    enable = true;
    settings.user = { inherit (identity) name email; };
    signing = {
      format = "openpgp";
      key = identity.gpgKey;
      signByDefault = true;
    };
  };

  # SSH
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*".AddKeysToAgent = "yes";
      "github.com" = {
        User = "git";
        IdentityFile = identity.sshKey;
        IdentitiesOnly = true;
      };
    };
  };
  # ssh asks in the terminal if there is one. Otherwise, such as in VS Code and
  # Claude Code, it uses the same dialog as GPG.
  home.sessionVariables.SSH_ASKPASS = lib.getExe ssh-askpass;
  services.ssh-agent = {
    enable = true;
    defaultMaximumIdentityLifetime = unlockedSeconds;
  };

  # GPG. The dialog also needs gcr on the system side (hosts/nixos).
  programs.gpg.enable = true;
  services.gpg-agent = {
    enable = true;
    enableSshSupport = false; # ssh-agent does this
    pinentry.package = pinentry;
    defaultCacheTtl = unlockedSeconds;
    maxCacheTtl = unlockedSeconds;
    # Refuse empty and very short passwords for new or changed keys, and don't
    # offer to save passwords in the keyring, where they would never be forgotten
    extraConfig = ''
      enforce-passphrase-constraints
      no-allow-external-cache
    '';
  };

  programs.bash.initExtra = ''
    if [[ ! -f "${identity.sshKey}" ]] ||
      ! gpg --batch --list-secret-keys ${identity.gpgKey} &> /dev/null; then
      echo "Git keys are not set up yet. Run: setup-keys"
    fi
  '';
}
