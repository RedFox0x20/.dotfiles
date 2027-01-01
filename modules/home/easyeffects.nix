# Equalizer, and turning other programs down while somebody talks in Discord.
# Change the settings in Easy Effects, from the app launcher. It saves them to the
# folder in easyEffects.settings, ready to commit: every 30 seconds while its
# window is open, and when you close it.
#
# What makes other programs quieter, and should stay as it is:
# - easyeffectsrc: "blocklist" has the voice calls, which play as they are on the
#   output from modules/nixos/pipewire.nix. "processAllInputs" is off, to leave the
#   microphone alone.
# - compressorrc: "sidechainInputDevice" is that output, which the compressor
#   listens to. While somebody talks it silences "wet", which leaves "dry": a
#   quarter of the sound, 12 dB less. Together they are the full sound.
{
  config,
  dotfiles,
  lib,
  ...
}:

{
  imports = [ ./dotfiles.nix ];

  # No default, so that computers don't share a folder by accident: the settings
  # contain the names of sound devices, and an equalizer suits certain speakers.
  # For a new computer, start with a copy of the folder of another one.
  options.easyEffects.settings = lib.mkOption {
    type = lib.types.str;
    example = "hosts/nixos/easyeffects";
    description = "The folder in this repository with the settings of this user on this computer.";
  };

  config = {
    services.easyeffects.enable = true;

    # The folder and not its files, as Easy Effects replaces those when it saves
    xdg.configFile."easyeffects/db".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/${config.easyEffects.settings}";
  };
}
