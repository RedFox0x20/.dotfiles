# Git identity, SSH and GPG.
#
# Neither keys nor the hosts that use them are declared, because they differ
# between computers. Create or import keys in Key Manager, which also sets up git
# to sign with one, and keeps SSH hosts in ~/.ssh/keymanager.conf.
{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  identity = {
    name = "RedFox0x20";
    email = "redfox0x20@gmail.com";
  };

  # Unlocked keys are forgotten after this long, and whenever the screen locks
  # (see modules/home/hypridle.nix).
  unlockedSeconds = 4 * 60 * 60;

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
      coreutils
      gnugrep
      gnused
      jq
      libnotify
      openssh
      util-linux # logger
    ];
    runtimeEnv.PINENTRY = lib.getExe pinentry;
    text = builtins.readFile ../../scripts/ssh-askpass.sh;
  };
in
{
  imports = [ inputs.keymanager.homeManagerModules.default ];

  programs.git = {
    enable = true;
    settings = {
      user = identity;
      # The first push of a new branch also sets its upstream
      push.autoSetupRemote = true;
    };
  };
  # Key Manager saves which key signs commits in ~/.gitconfig. Without that file
  # git would write to its other one, which is read-only because it is made here.
  home.activation.createGitconfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e "$HOME/.gitconfig" && ! -L "$HOME/.gitconfig" ]]; then
      run touch "$HOME/.gitconfig"
    fi
  '';

  # SSH
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*".AddKeysToAgent = "yes";
  };
  # On the desktop ssh asks in a window, even if there is a terminal: that of Key
  # Manager for the passphrase of a key. Key Manager has no window for the rest yet,
  # such as an unknown server, so that uses the same dialog as the agent of GnuPG.
  home.sessionVariables = {
    SSH_ASKPASS = lib.getExe ssh-askpass;
    SSH_ASKPASS_REQUIRE = "prefer";
  };
  # On the desktop Key Manager also asks in its window when git signs a commit, even
  # if there is a terminal. Only UWSM reads this file. In sessionVariables it would
  # apply without a desktop too, where signing would then fail instead of asking.
  xdg.configFile."uwsm/env-hyprland".text = ''
    export KEYMANAGER_PROMPT=window
  '';

  # Key Manager, whose agent is that of both SSH and GPG. systemd starts it when
  # a program needs it. It asks in its own window. When logged in over SSH, run
  # `keymanager agent terminal` to be asked there instead.
  programs.keymanager = {
    enable = true;
    # ~/.ssh/config is read-only because it is made here, so Key Manager keeps
    # hosts in ~/.ssh/keymanager.conf
    ssh.include = true;
    agent = {
      enable = true;
      socketActivation = true;
      sshAuthSock = true;
      gnupg = true;
    };
    defaultSettings.agent = {
      gnupg = true;
      # Knows the SSH keys from the start, and asks for the passphrase at the first
      # use. Otherwise ssh asks by itself after each restart of the agent. Servers
      # accept only a few keys, so name the right one with IdentityFile.
      offer_keys = true;
      forget_after_minutes = unlockedSeconds / 60;
    };
  };

  # GPG
  programs.gpg.enable = true;
  # For the agent of GnuPG, which the one of Key Manager starts behind it for new
  # keys and those that only GnuPG has. Its dialog also needs gcr on the system
  # side (hosts/nixos). services.gpg-agent would take the socket of Key Manager.
  home.file.".gnupg/gpg-agent.conf".text = ''
    grab
    pinentry-program ${lib.getExe pinentry}
    default-cache-ttl ${toString unlockedSeconds}
    max-cache-ttl ${toString unlockedSeconds}
    # Refuse empty and very short passwords for new or changed keys, and don't
    # offer to save passwords in the keyring, where they would never be forgotten
    enforce-passphrase-constraints
    no-allow-external-cache
  '';
}
