# shellcheck shell=bash
# Run by the rust-setup user service (home/red/development.nix).
# Installs stable Rust if no toolchain has been chosen yet.
if rustup default &> /dev/null; then
  echo "A default toolchain is already set."
  exit 0
fi
rustup default stable
rustup component add rust-src # needed by rust-analyzer
