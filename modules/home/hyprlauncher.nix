# App launcher, patched in pkgs/hyprlauncher
{ pkgs, ... }:

let
  # hyprlauncher uses the first size listed that has the icon, not the best one,
  # so this lists the largest sizes first.
  hicolor-index = pkgs.runCommand "hicolor-index.theme" { } ''
    index=${pkgs.hicolor-icon-theme}/share/icons/hicolor/index.theme
    dirs="$(sed -n 's/^Directories=//p' "$index" | tr ',' '\n' | tac | paste -sd ,)"
    sed "s|^Directories=.*|Directories=$dirs|" "$index" > "$out"
  '';
in
{
  home.packages = [
    (pkgs.callPackage ../../pkgs/hyprlauncher { })
    pkgs.inter
    pkgs.kdePackages.breeze-icons
    pkgs.nerd-fonts.jetbrains-mono
  ];

  # The look of hyprlauncher, matching the panels of the bar (quickshell/shell.qml
  # and ServicePanel.qml). Restart hyprlauncher to apply changes.
  xdg.configFile."hypr/hyprtoolkit.conf".text = ''
    background = rgb(1e212a)
    # The search box and its border
    base = rgb(2a2e3b)
    alternate_base = rgb(363b4c)
    text = rgb(e6e8ee)
    bright_text = rgb(e6e8ee)
    link_text = rgb(ff8cc6)
    accent = rgb(ff8cc6)
    accent_secondary = rgb(ff8cc6)

    rounding_large = 10
    rounding_small = 6

    font_family = Inter
    # In points: 16 pixels, as in the bar
    font_size = 12
    font_family_monospace = JetBrainsMono Nerd Font
    icon_theme = breeze-dark
  '';
  xdg.configFile."hypr/hyprlauncher.conf".text = ''
    general {
      # Opens on the recently and commonly used apps
      show_apps_on_open = 1
    }
    ui {
      # 16:9, like the monitors
      window_size = 1152 648
    }
    finders {
      # Runs the apps that need a terminal (Terminal=true in their desktop entry)
      desktop_terminal = kitty
    }
  '';

  # Steam puts the icons of its games in ~/.local/share/icons/hicolor, which
  # hyprlauncher ignores unless it has an index.theme.
  xdg.dataFile."icons/hicolor/index.theme".source = hicolor-index;
  # VS Code only has a 1024x1024 icon, a size that hicolor does not list
  xdg.dataFile."icons/hicolor/512x512/apps/vscode.png".source =
    "${pkgs.vscode}/share/pixmaps/vscode.png";
}
