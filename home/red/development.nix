{ pkgs, ... }:

let
  rust-setup = pkgs.writeShellApplication {
    name = "rust-setup";
    runtimeInputs = [ pkgs.rustup ];
    text = builtins.readFile ../../scripts/rust-setup.sh;
  };
in
{
  programs.vscode = {
    enable = true;
    # More extensions can be installed from inside VS Code. Settings are not
    # managed here because that would make them read-only in the editor.
    profiles.default.extensions = with pkgs.vscode-extensions; [
      anthropic.claude-code
      rust-lang.rust-analyzer
    ];
  };

  home.packages = with pkgs; [
    # Rust. rustup provides cargo and rustc; don't add those packages as well.
    gcc # linker
    pkg-config
    rustup

    fd
    jq
    ripgrep
    unzip
  ];
  home.sessionPath = [ "$HOME/.cargo/bin" ];

  # rustup comes without a compiler. This installs stable Rust once, and leaves
  # any toolchain you have chosen alone. Update Rust with `rustup update`.
  systemd.user.services.rust-setup = {
    Unit = {
      Description = "Install the stable Rust toolchain if there is none";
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
