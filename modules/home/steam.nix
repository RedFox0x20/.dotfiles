# The user side of Steam. The system side is in modules/nixos/steam.nix.
{ pkgs, ... }:

let
  steam-gamemode = pkgs.writeShellApplication {
    name = "steam-gamemode";
    runtimeInputs = with pkgs; [
      coreutils
      gamemode
      procps
    ];
    text = builtins.readFile ../../scripts/steam-gamemode.sh;
  };
in
{
  # Steam has no launch options that apply to every game, so this turns GameMode
  # on when a game starts. Games don't need gamemoderun in their launch options.
  systemd.user.services.steam-gamemode = {
    Unit = {
      Description = "Turn on GameMode for Steam games";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${steam-gamemode}/bin/steam-gamemode";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
