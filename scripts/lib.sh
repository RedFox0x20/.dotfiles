# shellcheck shell=bash
# Shared by the other scripts; not run directly.

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck disable=SC2034 # used by the scripts that source this file
flake="$repo#nixos"

die() {
  echo "Error: $*" >&2
  exit 1
}

# Asks a yes/no question. Anything but yes, including no input, means no.
confirm() {
  local answer=""
  read -r -p "$1 [y/N] " answer || true
  [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]
}

require_user() {
  ((EUID != 0)) || die "run this as your normal user, not with sudo"
}

# Prints the comment block at the top of the calling script
show_help() {
  sed -n '2,/^[^#]/{s/^# \{0,1\}//p;}' "$0"
}

# Updates the Rust toolchains, which rustup keeps outside the Nix store. Does
# nothing without rustup or before a toolchain is set; the rust-setup service
# installs the first one. A failure is only a warning: the system is fine.
update_rust() {
  command -v rustup > /dev/null || return 0
  rustup default &> /dev/null || return 0
  echo
  echo "Updating Rust"
  # rustup itself comes from Nix
  rustup update --no-self-update ||
    echo "Warning: Rust was not updated. Try again with: rustup update" >&2
}

# Flakes ignore files git doesn't know about, which is easy to miss
warn_untracked() {
  local files
  files="$(git -C "$repo" ls-files --others --exclude-standard -- '*.nix' scripts)"
  if [[ -n "$files" ]]; then
    echo "Warning: not tracked by git, so ignored by the build (use git add):" >&2
    echo "$files" >&2
  fi
}
