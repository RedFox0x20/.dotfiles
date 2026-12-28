#!/usr/bin/env bash
# Create the SSH keys and import the GPG keys declared in home/red/keys.nix.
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
Create the SSH keys and import the GPG keys declared in home/red/keys.nix.
Existing keys are never replaced. Every key must have a password.

Usage: setup-keys
EOF
  exit
fi

if ! declare -p SETUP_SSH_KEYS SETUP_GPG_KEYS &> /dev/null; then
  echo "Run the installed 'setup-keys' command instead of this file." >&2
  exit 1
fi

if [[ -t 0 ]]; then
  GPG_TTY="$(tty)"
  export GPG_TTY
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

# True if any part of the GPG key is stored without a password
gpg_unprotected() {
  local id="$1" grip info
  while read -r grip; do
    info="$(gpg-connect-agent "KEYINFO $grip" /bye)"
    # S KEYINFO <grip> <type> <serial> <id> <cached> <protection> ...
    if [[ "$(awk '$2 == "KEYINFO" { print $8 }' <<< "$info")" == C ]]; then
      return 0
    fi
  done < <(gpg --batch --with-colons --with-keygrip --list-secret-keys "$id" |
    awk -F: '$1 == "grp" { print $10 }')
  return 1
}

import_gpg() {
  local id="$1" file fingerprint
  echo "GPG: the private key $id is not on this machine."
  echo "Enter the path of your backup (made with: gpg --export-secret-keys --armor $id)."
  require_terminal
  read -r -e -p "Backup file: " file
  file="${file/#\~/$HOME}"
  [[ -f "$file" ]] || {
    echo "No such file: $file" >&2
    exit 1
  }

  fingerprint="$(gpg --batch --with-colons --import-options show-only --import "$file" 2> /dev/null |
    awk -F: -v id="$id" '
      $1 == "sec" { primary = 1 }
      $1 == "ssb" { primary = 0 }
      $1 == "fpr" && primary { fpr = $10; primary = 0 }
      ($1 == "sec" || $1 == "ssb") && substr($5, length($5) - length(id) + 1) == id { found = 1 }
      found && fpr { print fpr; exit }')" || true
  if [[ -z "$fingerprint" ]]; then
    echo "That file doesn't contain the private key $id. Nothing was imported." >&2
    exit 1
  fi

  gpg --batch --import "$file"
  # Mark it as your own key
  echo "$fingerprint:6:" | gpg --batch --import-ownertrust
}

setup_gpg() {
  local id="$1"
  if gpg --batch --list-secret-keys "$id" &> /dev/null; then
    echo "GPG: $id is present, keeping it."
  else
    import_gpg "$id"
  fi
  while gpg_unprotected "$id"; do
    echo "$id has no password. Set one now (Ctrl+C to stop)."
    require_terminal
    gpg --change-passphrase "$id" || true
  done
}

for path in "${!SETUP_SSH_KEYS[@]}"; do
  setup_ssh "$path" "${SETUP_SSH_KEYS[$path]}"
done
for id in "${SETUP_GPG_KEYS[@]}"; do
  setup_gpg "$id"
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

for id in "${SETUP_GPG_KEYS[@]}"; do
  echo "Testing the GPG key $id; GPG may ask for its password."
  echo test | gpg --local-user "$id" --detach-sign > /dev/null
done

echo
echo "All set. Add these where they are used, if they aren't there yet"
echo "(GitHub: https://github.com/settings/keys)."
for path in "${!SETUP_SSH_KEYS[@]}"; do
  echo
  echo "SSH key $path:"
  echo "${ssh_public[$path]}"
done
for id in "${SETUP_GPG_KEYS[@]}"; do
  echo
  echo "GPG key $id:"
  gpg --armor --export "$id"
done
