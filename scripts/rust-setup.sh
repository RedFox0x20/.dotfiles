# shellcheck shell=bash
# Run by the rust-setup user service (home/red/development.nix).
# Installs stable Rust if no toolchain has been chosen yet, and makes sure the
# default toolchain has the sources rust-analyzer needs.
if rustup default &> /dev/null; then
  echo "A default toolchain is already set."
else
  rustup default stable
fi

# Fails for toolchains added with `rustup toolchain link`, which have no
# components. Retrying would never help, so that is not an error.
if ! installed="$(rustup component list --installed)"; then
  echo "Can't manage components of the default toolchain, so rust-src was not checked."
elif ! grep -qx rust-src <<< "$installed"; then
  rustup component add rust-src
fi
