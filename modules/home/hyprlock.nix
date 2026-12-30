# Screen lock. The password check needs modules/nixos/hyprland.nix.
{
  programs.hyprlock = {
    enable = true;
    settings = {
      general.hide_cursor = true;
      background = [ { color = "rgb(16, 18, 24)"; } ];
      label = [
        {
          text = "$TIME";
          font_size = 72;
          color = "rgb(230, 232, 238)";
          position = "0, 140";
          halign = "center";
          valign = "center";
        }
      ];
      input-field = [
        {
          size = "320, 52";
          outline_thickness = 2;
          inner_color = "rgb(30, 33, 42)";
          outer_color = "rgb(80, 86, 104)";
          font_color = "rgb(230, 232, 238)";
          placeholder_text = "Password";
          position = "0, -20";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };
}
