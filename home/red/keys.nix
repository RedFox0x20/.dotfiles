# Git identity, SSH and GPG.
#
# SSH keys are declared here and created by running `setup-keys` once. Nix never
# creates, replaces or reads them: a rebuild can't ask for a password, and
# everything in the Nix store is world-readable.
#
# GPG keys are not declared, because they differ between computers. Create or
# import them in Key Manager, which also sets up git to sign with one.
{
  config,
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

  # SSH keys, by file name in ~/.ssh, with the hosts that use them. Each host
  # takes any ssh_config options. For a second account on the same server, make
  # up a host name and set the real one:
  #
  #   id_github_work = {
  #     type = "ed25519";
  #     hosts.github-work = {
  #       HostName = "github.com";
  #       User = "git";
  #     };
  #   };
  #
  # and clone with: git clone github-work:owner/repo
  sshKeys = {
    id_github = {
      type = "ed25519";
      hosts."github.com".User = "git";
    };
  };

  sshKeyPath = name: "${config.home.homeDirectory}/.ssh/${name}";

  sshHosts = lib.mapAttrsToList (
    name: key:
    lib.mapAttrs (
      _: options:
      options
      // {
        IdentityFile = sshKeyPath name;
        IdentitiesOnly = true;
      }
    ) key.hosts
  ) sshKeys;
  sshHostNames = lib.concatMap lib.attrNames sshHosts;

  # Unlocked keys are forgotten after this long, and whenever the screen locks
  # (see modules/home/hypridle.nix).
  unlockedSeconds = 4 * 60 * 60;

  setup-keys = pkgs.writeShellApplication {
    name = "setup-keys";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      openssh
    ];
    runtimeEnv = {
      SETUP_EMAIL = identity.email;
      SSH_ASKPASS_REQUIRE = "never"; # it explains each question in the terminal
      # Bash array: path to type
      SETUP_SSH_KEYS = lib.mapAttrs' (name: key: lib.nameValuePair (sshKeyPath name) key.type) sshKeys;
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
      coreutils
      gnugrep
      gnused
      jq
      libnotify
      util-linux # logger
    ];
    runtimeEnv.PINENTRY = lib.getExe pinentry;
    text = builtins.readFile ../../scripts/ssh-askpass.sh;
  };
in
{
  imports = [ inputs.keymanager.homeManagerModules.default ];

  assertions = [
    {
      assertion = lib.allUnique sshHostNames;
      message = "keys.nix: a host is listed under more than one SSH key.";
    }
  ];

  home.packages = [ setup-keys ];

  programs.git = {
    enable = true;
    settings.user = identity;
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
    settings = lib.mergeAttrsList (sshHosts ++ [ { "*".AddKeysToAgent = "yes"; } ]);
  };
  # On the desktop ssh asks in a window, even if there is a terminal: that of Key
  # Manager for the passphrase of a key, otherwise the same dialog as GPG.
  home.sessionVariables = {
    SSH_ASKPASS = lib.getExe ssh-askpass;
    SSH_ASKPASS_REQUIRE = "prefer";
  };

  # Key Manager, whose agent is that of both SSH and GPG. systemd starts it when
  # a program needs it. It asks in its own window. When logged in over SSH, run
  # `keymanager agent terminal` to be asked there instead.
  programs.keymanager = {
    enable = true;
    agent = {
      enable = true;
      socketActivation = true;
      sshAuthSock = true;
      gnupg = true;
    };
    defaultSettings.agent = {
      gnupg = true;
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

  programs.bash.initExtra = ''
    if ! { ${
      lib.concatMapStringsSep " && " (name: "[[ -f ${lib.escapeShellArg (sshKeyPath name)} ]]") (
        lib.attrNames sshKeys
      )
    }; }; then
      echo "Some SSH keys are not set up yet. Run: setup-keys"
    fi
  '';
}
