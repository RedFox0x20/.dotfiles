{
  description = "My Nix Config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, home-manager, ... }: 
	let
	nixlib = nixpkgs.lib;
	hmlib = home-manager.lib;
	system = "x86_64-linux";
	pkgs = nixpkgs.legacyPackages.${system};
  in {
	nixosConfigurations = {
		nixos = nixlib.nixosSystem {
			inherit system;
			modules = [ ./configuration.nix ];
		};
	};
	homeConfigurations = {
		red = hmlib.homeManagerConfiguration {
			inherit pkgs;
			modules = [ ./home.nix ];
		};
	};
  };
}
