# Equalizer, and turning other programs down while somebody talks in Discord.
# Open Easy Effects from the app launcher to try other values. The ones below are
# loaded again at each login, so copy what you want to keep to this file.
{ lib, pkgs, ... }:

let
  # Hz = dB. Prefer lowering to raising, as raised sound can distort.
  equalizer = {
    "32" = 0;
    "64" = 0;
    "125" = 0;
    "250" = 0;
    "500" = 0;
    "1000" = 0;
    "2000" = 0;
    "4000" = 0;
    "8000" = 0;
    "16000" = 0;
  };

  ducking = {
    threshold = -50; # dB; raise it if background noise in a call is enough
    attack = 50; # ms to turn the other programs down
    release = 500; # ms to turn them up again
  };

  frequencies = lib.sort (a: b: lib.toInt a < lib.toInt b) (lib.attrNames equalizer);
  bands = lib.listToAttrs (
    lib.imap0 (
      index: frequency:
      lib.nameValuePair "band${toString index}" {
        type = "Bell";
        frequency = lib.toInt frequency;
        gain = equalizer.${frequency};
        q = 1.41; # one octave wide
      }
    ) frequencies
  );

  # Settings that presets can't contain. services.easyeffects.settings only reaches
  # the main file, and not the device that the compressor listens to.
  writeSettings = pkgs.writeShellScript "easyeffects-settings" ''
    config="''${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/db"
    ${pkgs.coreutils}/bin/mkdir -p "$config"
    set_value() { ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$config/$1" "''${@:2}"; }

    set_value easyeffectsrc --group Window --key showTrayIcon --type bool false
    # Leave the microphone alone
    set_value easyeffectsrc --group EffectsPipelines --key processAllInputs --type bool false
    set_value compressorrc --group soe --group "Compressor#0" --key sidechainInputDevice voice-chat
  '';
in
{
  services.easyeffects = {
    enable = true;
    preset.output = "default";
    extraPresets.default.output = {
      # Voice calls play as they are, on the output from modules/nixos/pipewire.nix
      blocklist = [
        "WEBRTC VoiceEngine"
        "voice-chat-output"
      ];
      plugins_order = [
        "equalizer#0"
        "compressor#0"
      ];
      "equalizer#0" = {
        num-bands = lib.length frequencies;
        split-channels = false;
        left = bands;
        right = bands;
      };
      # While somebody talks the compressor silences "wet", which leaves "dry":
      # a quarter of the sound, 12 dB less. Together they are the full sound.
      "compressor#0" = {
        inherit (ducking) threshold attack release;
        ratio = 100;
        wet = -2.5;
        dry = -12.04;
        sidechain = {
          type = "External";
          mode = "RMS";
          source = "Middle";
        };
      };
    };
  };

  systemd.user.services.easyeffects.Service.ExecStartPre = "${writeSettings}";
}
