{
  description = "NixOS and home-manager configuration for red's desktop";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Over HTTPS, so that a new machine can fetch it before it has SSH keys
    keymanager = {
      url = "github:RedFox0x20/KeyManager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    {
      # home-manager is part of the system configuration (see hosts/nixos), so
      # one rebuild updates both.
      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [ ./hosts/nixos ];
      };

      # The patched app launcher, for use outside this configuration
      packages.x86_64-linux.hyprlauncher =
        nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/hyprlauncher
          { };

      # The patched VNC server, and the program that tells it where the cursor is.
      # Use them together, so that the picture follows the cursor between monitors
      # (docs/using-patches.md).
      packages.x86_64-linux.tigervnc =
        nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/tigervnc
          { };
      packages.x86_64-linux.vnc-follow-cursor =
        nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/tigervnc/follow-cursor.nix
          { };

      # For scripts/preview.sh
      packages.x86_64-linux.hyprlauncher-preview =
        nixpkgs.legacyPackages.x86_64-linux.callPackage ./pkgs/hyprlauncher
          { preview = true; };

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;
    };
}
