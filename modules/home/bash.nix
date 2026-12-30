{
  programs.bash = {
    enable = true;
    shellAliases = {
      nr = "~/.dotfiles/scripts/rebuild.sh"; # apply system and home changes
      nu = "nix flake update --flake ~/.dotfiles"; # update flake.lock only
      update = "~/.dotfiles/scripts/update.sh"; # update, build, review, switch
    };
  };
}
