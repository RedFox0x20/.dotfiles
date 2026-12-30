# Clipboard history, with a menu to pick from it
{ pkgs, ... }:

let
  hyprlauncher = pkgs.callPackage ../../pkgs/hyprlauncher { };

  clipboard-menu = pkgs.writeShellApplication {
    name = "clipboard-menu";
    runtimeInputs = [
      pkgs.cliphist
      hyprlauncher
      pkgs.wl-clipboard
    ];
    text = ''
      choice="$(cliphist list | hyprlauncher --dmenu)"
      if [[ -n "$choice" ]]; then
        cliphist decode <<< "$choice" | wl-copy
      fi
    '';
  };
in
{
  services.cliphist.enable = true;

  home.packages = [
    clipboard-menu
    pkgs.wl-clipboard
  ];
}
