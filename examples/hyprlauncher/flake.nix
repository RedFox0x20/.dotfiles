# Example: the patched hyprlauncher in a home-manager configuration.
#
# 1. Change "alice" below to your username.
# 2. Run: nix run home-manager/release-26.11 -- switch --flake .#alice
# 3. Bind a key to "hyprlauncher" in your Hyprland configuration.
#
# Already have a flake? Copy the hyprlauncher-patched input and the launcher module.
{
  description = "Example home-manager configuration with the patched hyprlauncher";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Without inputs.nixpkgs.follows, as the patches are made for the version of
    # hyprlauncher that this input pins and may not apply to another.
    hyprlauncher-patched.url = "github:RedFox0x20/.dotfiles";
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      hyprlauncher-patched,
      ...
    }:
    let
      system = "x86_64-linux";
      username = "alice";

      launcher = {
        home.packages = [ hyprlauncher-patched.packages.${system}.hyprlauncher ];

        # Restart hyprlauncher to apply changes
        xdg.configFile."hypr/hyprlauncher.conf".text = ''
          general {
            # Opens on the recently and commonly used apps
            show_apps_on_open = 1
          }
          ui {
            window_size = 1152 648
          }
          finders {
            # Runs the apps that need a terminal; change it to the one you use
            desktop_terminal = kitty
          }
        '';
      };
    in
    {
      homeConfigurations.${username} = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${system};
        modules = [
          launcher
          {
            home = {
              inherit username;
              homeDirectory = "/home/${username}";
              stateVersion = "26.11";
            };
          }
        ];
      };
    };
}
