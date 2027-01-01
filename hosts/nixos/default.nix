{ inputs, pkgs, ... }:

{
  imports = [
    ./autologin.nix
    ./hardware-configuration.nix
    ./keyboard.nix
    ./nvidia.nix
    ./remote-access.nix
    ./security.nix
    inputs.home-manager.nixosModules.home-manager

    # Programs and services, shared between computers
    ../../modules/nixos/bluetooth.nix
    ../../modules/nixos/gnome-keyring.nix
    ../../modules/nixos/gparted.nix
    ../../modules/nixos/gpu-screen-recorder.nix
    ../../modules/nixos/greetd.nix
    ../../modules/nixos/hyprland.nix
    ../../modules/nixos/monitor-brightness.nix
    ../../modules/nixos/pipewire.nix
    ../../modules/nixos/printing.nix
    ../../modules/nixos/steam.nix
    ../../modules/nixos/tailscale.nix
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
    # The text console, and so the login screen, has the size of the smallest
    # monitor (HDMI-A-1). At 4K it fills only a corner of this monitor. Hyprland
    # sets its own mode.
    kernelParams = [ "video=DP-1:1920x1080@60" ];
  };

  # Storage and memory. The /steam device is in hardware-configuration.nix;
  # nofail lets the machine boot without these drives.
  fileSystems."/steam".options = [ "nofail" ];
  # The 2 TB hard drive. It has no partitions.
  fileSystems."/hdd" = {
    device = "/dev/disk/by-uuid/82e1ebe9-82d0-42f6-8a36-861e288d12d5";
    fsType = "ext4";
    options = [ "nofail" ];
  };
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

  # Locale and keyboard layout
  time.timeZone = "Europe/London";
  i18n.defaultLocale = "en_GB.UTF-8";
  services.xserver.xkb.layout = "gb";
  console.keyMap = "uk";

  # Devices
  services.udisks2.enable = true;
  services.fwupd.enable = true;

  # System halves of programs that are configured in home/red or modules/home
  programs.dconf.enable = true; # GTK settings
  services.dbus.packages = [ pkgs.gcr_3 ]; # pinentry-gnome3 dialog
  # Open folders in Dolphin, and not VS Code. Set here because home-manager's version
  # is read-only, so that programs couldn't change any default.
  xdg.mime.defaultApplications."inode/directory" = "org.kde.dolphin.desktop";

  # Lets programs built for other Linux distributions run. VS Code extensions
  # that update themselves, such as Claude Code, download such programs.
  programs.nix-ld.enable = true;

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
    users.red = {
      imports = [ ../../home/red ];
      vnc.output = "DP-1"; # primaryMonitor in hypr/hyprland.lua
      easyEffects.settings = "hosts/nixos/easyeffects";
    };
  };

  # User programs belong in home/red or modules/home. vim stays here so root has an editor.
  environment.systemPackages = [ pkgs.vim ];
}
