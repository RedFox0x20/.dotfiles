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

# Flakes ignore files git doesn't know about, which is easy to miss
warn_untracked() {
  local files
  files="$(git -C "$repo" ls-files --others --exclude-standard -- '*.nix' scripts)"
  if [[ -n "$files" ]]; then
    echo "Warning: not tracked by git, so ignored by the build (use git add):" >&2
    echo "$files" >&2
  fi
}
