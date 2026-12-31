# Partition editor. Installed for the system, and not in home/red, because polkit
# only finds the action that lets it ask for root in the system profile.
{ pkgs, ... }:

{
  environment.systemPackages = [ pkgs.gparted ];
}
