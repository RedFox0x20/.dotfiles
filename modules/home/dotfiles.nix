# Where this repository is checked out. Files linked from here can be edited
# without a rebuild. Imported by the modules that need it.
{ config, ... }:

{
  _module.args.dotfiles = "${config.home.homeDirectory}/.dotfiles";
}
