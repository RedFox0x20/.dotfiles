# shellcheck shell=bash
# Started by VS Code as its Rust language server (home/red/development.nix).
# Runs rust-analyzer in the direnv environment of the open folder, so it sees
# the compiler and libraries of a project's flake.
#
# stdin and stdout belong to the language server protocol: nothing else here
# may read from or write to them.

# Fails if .envrc has not been allowed yet; continue without it then
if [[ -z "${RA_DIRENV_LOADED:-}" ]] && direnv exec . true < /dev/null >&2; then
  export RA_DIRENV_LOADED=1
  exec direnv exec . "$0" "$@"
fi

# The project's own version. rustup's fails if the toolchain doesn't have the
# rust-analyzer component.
if rust-analyzer --version &> /dev/null < /dev/null; then
  exec rust-analyzer "$@"
fi

# FALLBACK_SERVER uses the standard library sources from nixpkgs, unless
# RUST_SRC_PATH is set. Prefer those of the toolchain, which match its version.
if [[ -z "${RUST_SRC_PATH:-}" ]] && sysroot="$(rustc --print sysroot < /dev/null)"; then
  sources="$sysroot/lib/rustlib/src/rust/library"
  if [[ -d "$sources" ]]; then
    export RUST_SRC_PATH="$sources"
  fi
fi
exec "$FALLBACK_SERVER" "$@"
