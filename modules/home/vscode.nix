{ lib, pkgs, ... }:

let
  rust-analyzer-direnv = pkgs.writeShellApplication {
    name = "rust-analyzer-direnv";
    runtimeInputs = [ pkgs.direnv ];
    runtimeEnv.FALLBACK_SERVER = lib.getExe pkgs.rust-analyzer;
    text = builtins.readFile ../../scripts/rust-analyzer.sh;
  };
in
{
  imports = [ ./direnv.nix ];

  programs.vscode = {
    enable = true;

    # Startup options (~/.vscode/argv.json), read-only outside this repository
    argvSettings = {
      # VS Code doesn't recognise Hyprland as a desktop with a keyring, so name
      # the one enabled in modules/nixos/gnome-keyring.nix
      password-store = "gnome-libsecret";

      # Matches telemetry.telemetryLevel below. Without it, VS Code tries to add
      # it to the read-only file at every start.
      enable-crash-reporter = false;
    };

    profiles.default = {
      # More extensions can be installed from inside VS Code.
      extensions = with pkgs.vscode-extensions; [
        anthropic.claude-code
        mkhl.direnv # project environments for terminals, tasks and tests
        rust-lang.rust-analyzer
      ];

      # Merged into settings.json on every rebuild. The file stays editable, and
      # settings that aren't listed here are left alone.
      mutableUserSettings = true;
      userSettings = {
        # No built-in AI features; the Claude Code extension is used instead
        "chat.disableAIFeatures" = true;
        "chat.copilotCliCommand.enabled" = false;

        # Only send Claude the files and selections that are @-mentioned
        "claudeCode.attachOpenFile" = false;
        "claudeCode.attachSelection" = false;

        # Keep the old design of the Claude Code extension
        "claudeCode.newLook" = false;

        # Also turns off telemetry in the Claude Code extension
        "telemetry.telemetryLevel" = "off";

        # Use the Rust toolchain and libraries of the project's flake
        "rust-analyzer.server.path" = lib.getExe rust-analyzer-direnv;

        # Never run Cline, even if Settings Sync installs it
        "extensions.allowed" = {
          "*" = true;
          "saoudrizwan.claude-dev" = false;
        };
      };
    };
  };
}
