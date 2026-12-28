#!/usr/bin/env bash
# Create the SSH key and import the GPG key declared in home/red/keys.nix.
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
Create the SSH key and import the GPG key declared in home/red/keys.nix.
Existing keys are never replaced. Every key must have a password.

Usage: setup-keys
EOF
  exit
fi

if [[ -z "${SETUP_SSH_KEY:-}" || -z "${SETUP_GPG_KEY:-}" ]]; then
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
  local dir tmp
  dir="$(dirname -- "$SETUP_SSH_KEY")"
  mkdir -p -- "$dir"

  if [[ -e "$SETUP_SSH_KEY" ]]; then
    echo "SSH: $SETUP_SSH_KEY exists, keeping it."
    while ssh_unprotected "$SETUP_SSH_KEY"; do
      echo "It has no password. Set one now (Ctrl+C to stop)."
      require_terminal
      ssh-keygen -p -f "$SETUP_SSH_KEY" || true
    done
    return
  fi

  if [[ -e "$SETUP_SSH_KEY.pub" ]]; then
    echo "SSH: $SETUP_SSH_KEY.pub exists, but its private key doesn't." >&2
    echo "Restore the private key, or move the .pub file away to create a new key." >&2
    exit 1
  fi

  require_terminal
  # Created elsewhere and moved into place only once it has a password
  tmp="$(mktemp -d "$dir/.setup-keys.XXXXXX")"
  # shellcheck disable=SC2064 # expand now, tmp is local
  trap "rm -rf -- '$tmp'" EXIT
  echo "SSH: creating $SETUP_SSH_KEY. Choose a password for it."
  while true; do
    ssh-keygen -q -t "$SETUP_SSH_KEY_TYPE" -C "$SETUP_EMAIL" -f "$tmp/key"
    ssh_unprotected "$tmp/key" || break
    echo "A password is required. Try again (Ctrl+C to stop)."
    rm -- "$tmp/key" "$tmp/key.pub"
  done
  # ln fails rather than overwrite an existing file
  ln -- "$tmp/key" "$SETUP_SSH_KEY"
  ln -- "$tmp/key.pub" "$SETUP_SSH_KEY.pub"
  rm -rf -- "$tmp"
}

# True if any part of the GPG key is stored without a password
gpg_unprotected() {
  local grip info
  while read -r grip; do
    info="$(gpg-connect-agent "KEYINFO $grip" /bye)"
    # S KEYINFO <grip> <type> <serial> <id> <cached> <protection> ...
    if [[ "$(awk '$2 == "KEYINFO" { print $8 }' <<< "$info")" == C ]]; then
      return 0
    fi
  done < <(gpg --batch --with-colons --with-keygrip --list-secret-keys "$SETUP_GPG_KEY" |
    awk -F: '$1 == "grp" { print $10 }')
  return 1
}

import_gpg() {
  local file fingerprint
  echo "GPG: the private key $SETUP_GPG_KEY is not on this machine."
  echo "Enter the path of your backup (made with: gpg --export-secret-keys --armor $SETUP_GPG_KEY)."
  read -r -e -p "Backup file: " file
  file="${file/#\~/$HOME}"
  [[ -f "$file" ]] || {
    echo "No such file: $file" >&2
    exit 1
  }

  fingerprint="$(gpg --batch --with-colons --import-options show-only --import "$file" 2> /dev/null |
    awk -F: -v id="$SETUP_GPG_KEY" '
      $1 == "sec" { primary = 1 }
      $1 == "ssb" { primary = 0 }
      $1 == "fpr" && primary { fpr = $10; primary = 0 }
      ($1 == "sec" || $1 == "ssb") && substr($5, length($5) - length(id) + 1) == id { found = 1 }
      found && fpr { print fpr; exit }')" || true
  if [[ -z "$fingerprint" ]]; then
    echo "That file doesn't contain the private key $SETUP_GPG_KEY. Nothing was imported." >&2
    exit 1
  fi

  gpg --batch --import "$file"
  # Mark it as your own key
  echo "$fingerprint:6:" | gpg --batch --import-ownertrust
}

setup_gpg() {
  if gpg --batch --list-secret-keys "$SETUP_GPG_KEY" &> /dev/null; then
    echo "GPG: $SETUP_GPG_KEY is present, keeping it."
  else
    import_gpg
  fi
  while gpg_unprotected; do
    echo "The GPG key has no password. Set one now (Ctrl+C to stop)."
    require_terminal
    gpg --change-passphrase "$SETUP_GPG_KEY" || true
  done
}

setup_ssh
setup_gpg

# Read from the private key, because the .pub file could belong to another key
echo "Reading the public SSH key; enter the SSH key's password."
ssh_public="$(ssh-keygen -y -f "$SETUP_SSH_KEY")"
if [[ -f "$SETUP_SSH_KEY.pub" ]] &&
  [[ "$(awk '{ print $1, $2; exit }' "$SETUP_SSH_KEY.pub")" != "$(awk '{ print $1, $2; exit }' <<< "$ssh_public")" ]]; then
  echo "Warning: $SETUP_SSH_KEY.pub belongs to another key, which can make SSH logins fail." >&2
  echo "Move it away, then run: ssh-keygen -y -f $SETUP_SSH_KEY > $SETUP_SSH_KEY.pub" >&2
fi

echo "Testing the signing key; GPG may ask for its password."
echo test | gpg --local-user "$SETUP_GPG_KEY" --detach-sign > /dev/null

echo
echo "All set. Add these to GitHub if they aren't there yet (https://github.com/settings/keys)."
echo
echo "SSH key:"
echo "$ssh_public"
echo
echo "GPG key:"
gpg --armor --export "$SETUP_GPG_KEY"
