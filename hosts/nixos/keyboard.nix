# Keychron Q6 HE. If it doesn't work over USB, run scripts/keyboard-check.sh.
{ pkgs, ... }:

{
  services.udev.packages = [
    # Access to the keyboard's configuration interface only, for Keychron
    # Launcher. Avoid hardware.keyboard.qmk while nixpkgs 26.11 ships rules that
    # open every raw HID device: any program could then record key presses.
    # Fix: https://github.com/NixOS/nixpkgs/pull/607710
    (pkgs.callPackage ../../pkgs/qmk-udev-rules.nix { })

    # Keychron HE keyboards also present a joystick, which games mistake for a
    # controller. Delete this rule to use the keyboard's own Gamepad Mode.
    # It must run after 60-input-id.rules and before 70-uaccess.rules.
    (pkgs.writeTextFile {
      name = "keychron-no-joystick-rules";
      destination = "/lib/udev/rules.d/69-keychron-no-joystick.rules";
      text = ''
        SUBSYSTEM=="input", ATTRS{idVendor}=="3434", ENV{ID_INPUT_JOYSTICK}=="?*", ENV{ID_INPUT_JOYSTICK}=""
      '';
    })
  ];
}
