{ lib, pkgs, ... }:

let
  rust-setup = pkgs.writeShellApplication {
    name = "rust-setup";
    runtimeInputs = [
      pkgs.gnugrep
      pkgs.rustup
    ];
    text = builtins.readFile ../../scripts/rust-setup.sh;
  };

  rust-analyzer-direnv = pkgs.writeShellApplication {
    name = "rust-analyzer-direnv";
    runtimeInputs = [ pkgs.direnv ];
    runtimeEnv.FALLBACK_SERVER = lib.getExe pkgs.rust-analyzer;
    text = builtins.readFile ../../scripts/rust-analyzer.sh;
  };
in
{
  programs.vscode = {
    enable = true;

    # Startup options (~/.vscode/argv.json), read-only outside this repository
    argvSettings = {
      # VS Code doesn't recognise Hyprland as a desktop with a keyring, so name
      # the one enabled in hosts/nixos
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

  # Turn off usage metrics and error reports in Claude Code, also when it runs
  # outside VS Code
  home.sessionVariables = {
    DISABLE_TELEMETRY = "1";
    DISABLE_ERROR_REPORTING = "1";
  };

  home.packages = with pkgs; [
    # Rust. rustup provides cargo and rustc; don't add those packages as well.
    gcc # linker
    pkg-config
    rustup

    fd
    jq
    nodejs
    python3
    ripgrep
    unzip
  ];
  home.sessionPath = [ "$HOME/.cargo/bin" ];

  # rustup comes without a compiler. This installs stable Rust if there is no
  # toolchain yet, and adds the sources rust-analyzer needs to the default one.
  # scripts/update.sh updates the toolchains; `rustup update` does only that.
  systemd.user.services.rust-setup = {
    Unit = {
      Description = "Set up the Rust toolchain";
      StartLimitIntervalSec = 0;
    };
    Service = {
      # Not oneshot: a rebuild should not wait for the download
      Type = "exec";
      ExecStart = "${rust-setup}/bin/rust-setup";
      # Retry until the network is up
      Restart = "on-failure";
      RestartSec = 60;
    };
    Install.WantedBy = [ "default.target" ];
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };
}
