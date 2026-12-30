{ pkgs, ... }:

let
  rust-setup = pkgs.writeShellApplication {
    name = "rust-setup";
    runtimeInputs = [
      pkgs.gnugrep
      pkgs.rustup
    ];
    text = builtins.readFile ../../scripts/rust-setup.sh;
  };
in
{
  # rustup provides cargo and rustc; don't add those packages as well.
  home.packages = with pkgs; [
    gcc # linker
    pkg-config
    rustup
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
}
