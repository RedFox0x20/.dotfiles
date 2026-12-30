# Hyprland, Quickshell, fonts and theme. The system side of Hyprland (package,
# session, portals) is in hosts/nixos/default.nix.
{
  config,
  dotfiles,
  pkgs,
  ...
}:

let
  # With more space around everything, for which there are no settings
  hyprlauncher =
    (pkgs.hyprlauncher.override {
      hyprtoolkit = pkgs.hyprtoolkit.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../../pkgs/hyprtoolkit-textbox-padding.patch ];
      });
    }).overrideAttrs
      (old: {
        patches = (old.patches or [ ]) ++ [ ../../pkgs/hyprlauncher-spacing.patch ];
      });

  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = with pkgs; [
      coreutils
      grim
      libnotify
      slurp
      wl-clipboard
    ];
    text = ''
      # Usage: screenshot area|screen
      dir="$HOME/Pictures/Screenshots"
      mkdir -p "$dir"
      file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

      if [[ "''${1:-area}" == area ]]; then
        # Escape cancels the selection
        region="$(slurp)" || exit 0
        grim -g "$region" "$file"
      else
        grim "$file"
      fi

      wl-copy --type image/png < "$file"
      notify-send --icon "$file" "Screenshot saved and copied" "$file"
    '';
  };

  clipboard-menu = pkgs.writeShellApplication {
    name = "clipboard-menu";
    runtimeInputs = [
      pkgs.cliphist
      hyprlauncher
      pkgs.wl-clipboard
    ];
    text = ''
      choice="$(cliphist list | hyprlauncher --dmenu)"
      if [[ -n "$choice" ]]; then
        cliphist decode <<< "$choice" | wl-copy
      fi
    '';
  };

  # hyprlauncher uses the first size listed that has the icon, not the best one,
  # so this lists the largest sizes first.
  hicolor-index = pkgs.runCommand "hicolor-index.theme" { } ''
    index=${pkgs.hicolor-icon-theme}/share/icons/hicolor/index.theme
    dirs="$(sed -n 's/^Directories=//p' "$index" | tr ',' '\n' | tac | paste -sd ,)"
    sed "s|^Directories=.*|Directories=$dirs|" "$index" > "$out"
  '';
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua";
    # NixOS installs Hyprland and its portal, and UWSM runs the session.
    # With UWSM, systemd.enable would end the session right after login.
    package = null;
    portalPackage = null;
    systemd.enable = false;
    # Loaded from the repository, so edits apply as soon as you save.
    extraConfig = ''require("${dotfiles}/hypr/hyprland.lua")'';
  };

  # Gives the UWSM session the variables set by home-manager
  xdg.configFile."uwsm/env".source =
    "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh";

  # Also linked to the repository for live editing
  programs.quickshell = {
    enable = true;
    systemd.enable = true;
  };
  xdg.configFile."quickshell".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/quickshell";

  home.packages = with pkgs; [
    brightnessctl
    hyprlauncher
    kdePackages.breeze-icons
    kdePackages.dolphin
    playerctl
    wl-clipboard
    xrandr # sets the X11 primary monitor in hypr/hyprland.lua

    clipboard-menu
    screenshot

    inter # the bar
    nerd-fonts.jetbrains-mono
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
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
    ui {
      # Tall enough for nine results
      window_size = 640 480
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

  fonts.fontconfig = {
    enable = true;
    defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" ];
      sansSerif = [ "Noto Sans" ];
      serif = [ "Noto Serif" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };

  # Dark theme
  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
  };
  # KDE apps such as Dolphin turn light without the KDE platform theme. It takes
  # its colours from kdeglobals.
  qt = {
    enable = true;
    platformTheme = {
      name = "kde";
      package = pkgs.kdePackages.plasma-integration;
    };
    style.name = "breeze";
  };
  xdg.configFile."kdeglobals".source =
    "${pkgs.kdePackages.breeze}/share/color-schemes/BreezeDark.colors";
}
