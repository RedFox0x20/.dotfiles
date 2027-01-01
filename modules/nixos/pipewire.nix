# Sound
{
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # An output of its own for voice calls. It plays through the default output.
    # EasyEffects listens to it, to turn other programs down while somebody talks
    # (modules/home/easyeffects.nix, which also uses these names).
    extraConfig.pipewire."50-voice-chat"."context.modules" = [
      {
        name = "libpipewire-module-loopback";
        args = {
          "node.description" = "Voice chat";
          "audio.position" = [
            "FL"
            "FR"
          ];
          "capture.props" = {
            "node.name" = "voice-chat";
            "media.class" = "Audio/Sink";
            # Never the default output, which it plays through
            "priority.session" = 0;
          };
          "playback.props" = {
            "node.name" = "voice-chat-output";
            "node.passive" = true;
          };
        };
      }
    ];
    # The voices in Discord. Its other sounds, and the microphone, are left alone.
    extraConfig.pipewire-pulse."50-voice-chat"."stream.rules" = [
      {
        matches = [
          {
            "application.name" = "WEBRTC VoiceEngine";
            "media.class" = "Stream/Output/Audio";
          }
        ];
        actions.update-props."target.object" = "voice-chat";
      }
    ];
  };
}
