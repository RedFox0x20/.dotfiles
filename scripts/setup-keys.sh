#!/usr/bin/env bash
# Create the SSH keys declared in home/red/keys.nix.
# Existing keys are never replaced. Every key must have a password.
#
# Usage: setup-keys
#
# This file is packaged as the `setup-keys` command, which fills in the
# settings below. Don't run it directly.
set -euo pipefail
umask 077

if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
  cat << 'EOF'
Create the SSH keys declared in home/red/keys.nix.
Existing keys are never replaced. Every key must have a password.

Usage: setup-keys
EOF
  exit
fi

if ! declare -p SETUP_SSH_KEYS &> /dev/null; then
  echo "Run the installed 'setup-keys' command instead of this file." >&2
  exit 1
fi

# Setting a password needs a terminal; without one the loops below never end
require_terminal() {
  if [[ ! -t 0 ]]; then
    echo "A password is needed. Run setup-keys in a terminal." >&2
    exit 1
  fi
}

# True if an SSH key opens without a password. Stops if the key can't be read,
# so a damaged key is never mistaken for a protected one.
ssh_unprotected() {
  local message
  if message="$(ssh-keygen -y -P "" -f "$1" 2>&1 > /dev/null)"; then
    return 0
  fi
  if [[ "$message" != *"incorrect passphrase"* ]]; then
    echo "Can't read $1: $message" >&2
    exit 1
  fi
  return 1
}

setup_ssh() {
  local path="$1" type="$2" dir tmp
  dir="$(dirname -- "$path")"
  mkdir -p -- "$dir"

  if [[ -e "$path" ]]; then
    echo "SSH: $path exists, keeping it."
    while ssh_unprotected "$path"; do
      echo "It has no password. Set one now (Ctrl+C to stop)."
      require_terminal
      ssh-keygen -p -f "$path" || true
    done
    return
  fi

  if [[ -e "$path.pub" ]]; then
    echo "SSH: $path.pub exists, but its private key doesn't." >&2
    echo "Restore the private key, or move the .pub file away to create a new key." >&2
    exit 1
  fi

  require_terminal
  # Created elsewhere and moved into place only once it has a password
  tmp="$(mktemp -d "$dir/.setup-keys.XXXXXX")"
  # shellcheck disable=SC2064 # expand now, tmp is local
  trap "rm -rf -- '$tmp'" EXIT
  echo "SSH: creating $path. Choose a password for it."
  while true; do
    ssh-keygen -q -t "$type" -C "$SETUP_EMAIL" -f "$tmp/key"
    ssh_unprotected "$tmp/key" || break
    echo "A password is required. Try again (Ctrl+C to stop)."
    rm -- "$tmp/key" "$tmp/key.pub"
  done
  # ln fails rather than overwrite an existing file
  ln -- "$tmp/key" "$path"
  ln -- "$tmp/key.pub" "$path.pub"
  rm -rf -- "$tmp"
}

for path in "${!SETUP_SSH_KEYS[@]}"; do
  setup_ssh "$path" "${SETUP_SSH_KEYS[$path]}"
done

# Read from the private keys, because a .pub file could belong to another key
declare -A ssh_public
for path in "${!SETUP_SSH_KEYS[@]}"; do
  echo "Reading the public key of $path; enter its password."
  ssh_public[$path]="$(ssh-keygen -y -f "$path")"
  if [[ -f "$path.pub" ]] &&
    [[ "$(awk '{ print $1, $2; exit }' "$path.pub")" != "$(awk '{ print $1, $2; exit }' <<< "${ssh_public[$path]}")" ]]; then
    echo "Warning: $path.pub belongs to another key, which can make SSH logins fail." >&2
    echo "Move it away, then run: ssh-keygen -y -f $path > $path.pub" >&2
  fi
done

echo
echo "All set. Add these where they are used, if they aren't there yet"
echo "(GitHub: https://github.com/settings/keys)."
for path in "${!SETUP_SSH_KEYS[@]}"; do
  echo
  echo "SSH key $path:"
  echo "${ssh_public[$path]}"
done
