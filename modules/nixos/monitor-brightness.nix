# Lets the user at the computer set the brightness of monitors (DDC/CI), for the control
# panel of the bar. ddcutil is in modules/home/quickshell.nix.
{
  hardware.i2c.enable = true;
}
