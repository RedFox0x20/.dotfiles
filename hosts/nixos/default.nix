{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ./keyboard.nix
    ./nvidia.nix
    ./remote-access.nix
    ./security.nix
    inputs.home-manager.nixosModules.home-manager
  ];

  # DO NOT CHANGE -- the NixOS version this machine was first installed with,
  # not the version it runs now.
  system.stateVersion = "26.05";

  # Boot
  boot = {
    loader = {
      systemd-boot = {
        enable = true;
        # Every entry keeps a kernel and initrd on /boot, which is small.
        configurationLimit = 10;
      };
      efi.canTouchEfiVariables = true;
    };
    kernelPackages = pkgs.linuxPackages_latest;
    kernelModules = [ "ntsync" ]; # faster Windows thread syncing in Proton
  };

  # Storage and memory. The /steam device is in hardware-configuration.nix;
  # nofail lets the machine boot without that drive.
  fileSystems."/steam".options = [ "nofail" ];
  zramSwap.enable = true;

  # Nix
  nix = {
    settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };
  # Remove the deleted generations from the boot menu; they no longer boot
  systemd.services.nix-gc.postStart = ''
    /nix/var/nix/profiles/system/bin/switch-to-configuration boot
  '';
  nixpkgs.config.allowUnfree = true;

  # The commit each generation was built from, shown by scripts/rollback.sh
  system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;

  # Networking (firewall and DNS are in security.nix)
  networking = {
    hostName = "nixos";
    networkmanager.enable = true;
    # Enabled by NetworkManager by default. It probes new serial devices and can
    # hold the port; only mobile broadband modems need it.
    modemmanager.enable = false;
  };

  # Sign in once with `tailscale up`; the login is kept in /var/lib/tailscale.
  services.tailscale = {
    enable = true;
    openFirewall = true;
    useRoutingFeatures = "client";
    extraSetFlags = [ "--operator=red" ];
  };

  # Locale and keyboard layout
  time.timeZone = "Europe/London";
  i18n.defaultLocale = "en_GB.UTF-8";
  services.xserver.xkb.layout = "gb";
  console.keyMap = "uk";

  # Printing, including network printers
  services.printing.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # Sound
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Devices
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.udisks2.enable = true;
  services.fwupd.enable = true;

  # Desktop session. UWSM starts graphical-session.target, which the user
  # services in home/red depend on.
  programs.hyprland = {
    enable = true;
    withUWSM = true;
    xwayland.enable = true;
  };
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    # Logs in once after starting the computer, so that VNC works without anyone
    # at the keyboard. The session locks itself at once: lock-autologin
    # (home/red/services.nix) sees this file, and ends the session if it can't.
    settings.initial_session = {
      user = "red";
      command = pkgs.writeShellScript "autologin" ''
        set -eu
        ${pkgs.coreutils}/bin/touch "$XDG_RUNTIME_DIR/autologin"
        exec uwsm start -e -D Hyprland hyprland.desktop
      '';
    };
    settings.default_session = {
      user = "greeter";
      command = lib.concatStringsSep " " [
        (lib.getExe pkgs.tuigreet)
        "--time"
        "--remember"
        "--asterisks"
        "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
        "--cmd 'uwsm start -e -D Hyprland hyprland.desktop'"
      ];
    };
  };

  # System halves of programs that are configured in home/red
  programs.dconf.enable = true; # GTK settings
  # Lets hyprlock check the password. It also unlocks the keyring, which the
  # automatic login can't do.
  security.pam.services.hyprlock.enableGnomeKeyring = true;
  services.dbus.packages = [ pkgs.gcr_3 ]; # pinentry-gnome3 dialog
  services.gnome.gnome-keyring.enable = true;
  services.gnome.gcr-ssh-agent.enable = false; # home/red/keys.nix runs ssh-agent
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Lets programs built for other Linux distributions run. VS Code extensions
  # that update themselves, such as Claude Code, download such programs.
  programs.nix-ld.enable = true;

  # Games
  programs.steam.enable = true;
  programs.gamemode.enable = true;

  # Users
  users.users.red = {
    isNormalUser = true;
    description = "Red";
    extraGroups = [
      "audio"
      "dialout" # serial devices
      "gamemode"
      "networkmanager"
      "wheel"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    # Existing files in the way are kept as <name>.backup-<time>. A fixed name
    # would stop activation when an older backup already exists.
    backupCommand = pkgs.writeShellScript "backup-file" ''
      exec ${pkgs.coreutils}/bin/mv -vT -- "$1" "$1.backup-$(${pkgs.coreutils}/bin/date +%Y%m%d-%H%M%S)"
    '';
    extraSpecialArgs = { inherit inputs; };
    users.red = import ../../home/red;
  };

  # User programs belong in home/red. vim stays here so root has an editor.
  environment.systemPackages = [ pkgs.vim ];
}
