# The system side of screen recording: lets the recorder read the screen from the
# graphics card without asking for a password. The user side is in
# modules/home/capture.nix.
{
  programs.gpu-screen-recorder.enable = true;
}
