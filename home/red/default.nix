{ config, pkgs, ... }:

{
  imports = [
    ./autostart.nix
    ./desktop.nix
    ./development.nix
    ./gaming.nix
    ./keys.nix
    ./services.nix
    ./vnc.nix
  ];

  # DO NOT CHANGE -- the version this home was first set up with.
  home.stateVersion = "26.05";

  # Where this repository is checked out. Files linked from here (see
  # desktop.nix) can be edited without a rebuild.
  _module.args.dotfiles = "${config.home.homeDirectory}/.dotfiles";

  home.sessionVariables.EDITOR = "vim";

  home.packages = with pkgs; [
    # Graphics
    blender

    # Sound
    pamixer
    pavucontrol
    pulseaudio # pactl
    pulsemixer

    # Processes
    psmisc
  ];

  programs.bash = {
    enable = true;
    shellAliases = {
      nr = "~/.dotfiles/scripts/rebuild.sh"; # apply system and home changes
      nu = "nix flake update --flake ~/.dotfiles"; # update flake.lock only
      update = "~/.dotfiles/scripts/update.sh"; # update, build, review, switch
    };
  };

  programs.kitty = {
    enable = true;
    font.name = "JetBrainsMono Nerd Font";
  };

  programs.brave.enable = true;
  programs.discord.enable = true;
  programs.htop.enable = true;
  programs.man.enable = true;
}
