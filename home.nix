{ config, pkgs, ... }:
{
  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = "red";
  home.homeDirectory = "/home/red";

  # DO NOT CHANGE - Refers to the initial version of the system.
  home.stateVersion = "26.05"; 
 
  nixpkgs.config.allowUnfree = true;

  home.packages = [
  ];

  # Non-home-manager configs "abc".source = dotfiles/abc.conf
  # Or .text to set directly
  home.file = {
  };

  home.sessionVariables = {
    EDITOR = "vim";
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  # Hyprland & Quickshell
  programs.quickshell = {
	enable = true;
	systemd.enable = true;
  };
  xdg.configFile."quickshell" = {
	source = config.lib.file.mkOutOfStoreSymlink ./quickshell;
	recursive = true;
  };
  xdg.configFile."hypr" = {
	source = config.lib.file.mkOutOfStoreSymlink ./hypr;
	recursive = true;
  };

  programs.bash = {
	enable = true;

	shellAliases = {
		"hr" = "home-manager switch --flake ~/.dotfiles/ -b backup";
		"nr" = "sudo nixos-rebuild switch --flake ~/.dotfiles/";
		"nu" = "nix flake update --flake .";
		"update" = "cd ~/.dotfiles/ && nu && nr && hr";
	};
  };

  programs.kitty = {
	enable = true;
	#themeFile = "BlackMetal";
  };

  programs.chromium = {
	enable = true;
	package = pkgs.brave;
	extensions = [];
  };

  programs.discord.enable = true;
  programs.htop.enable = true;
  programs.man.enable = true;

  # Git
  programs.git = {
	enable = true;
	signing = {
		key = "CDA9E1ED9F4AA619";
		signByDefault = true;
	};
	settings = {
		user.name = "RedFox0x20";
		user.email = "redfox0x20@gmail.com";
		extraConfig.gpg.program = "gpg";
	};
  };
  
  # GPG
  programs.gpg.enable = true;
  services.gpg-agent.enable = true;

  # Set dark themes
  gtk = {
	enable = true;
	theme = {
		name = "Adwaita-dark";
	};
  };

  qt = {
	enable = true;
	style = { name = "adwaita-dark"; };
  };
}
