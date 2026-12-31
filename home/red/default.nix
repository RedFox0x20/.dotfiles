# The programs and settings of red, on every computer. Each program has its own file
# in modules/home, so a computer that needs fewer can import those files instead.
{ pkgs, ... }:

{
  imports = [
    ./autostart.nix
    ./keys.nix

    ../../modules/home/bash.nix
    ../../modules/home/capture.nix
    ../../modules/home/claude-code.nix
    ../../modules/home/clipboard.nix
    ../../modules/home/direnv.nix
    ../../modules/home/fonts.nix
    ../../modules/home/gh.nix
    ../../modules/home/hypridle.nix
    ../../modules/home/hyprland.nix
    ../../modules/home/hyprlauncher.nix
    ../../modules/home/hyprlock.nix
    ../../modules/home/kitty.nix
    ../../modules/home/mako.nix
    ../../modules/home/quickshell.nix
    ../../modules/home/rust.nix
    ../../modules/home/steam.nix
    ../../modules/home/theme.nix
    ../../modules/home/udiskie.nix
    ../../modules/home/update-reminder.nix
    ../../modules/home/vnc.nix
    ../../modules/home/vscode.nix
  ];

  # DO NOT CHANGE -- the version this home was first set up with.
  home.stateVersion = "26.05";

  home.sessionVariables.EDITOR = "vim";

  home.packages = with pkgs; [
    # Graphics
    blender
    hyprpicker # color picker

    # Sound
    pamixer
    pavucontrol
    pulseaudio # pactl
    pulsemixer

    # Files
    kdePackages.dolphin
    unzip

    # Development
    fd
    jq
    nodejs
    python3
    ripgrep

    # Processes
    psmisc
  ];

  programs.brave.enable = true;
  programs.discord.enable = true;
  programs.htop.enable = true;
  programs.man.enable = true;

  # Asks for the codes when pairing. The bar hides its tray icon.
  services.blueman-applet.enable = true;
  # Tray icon, shown by the Quickshell bar
  services.tailscale-systray.enable = true;
}
