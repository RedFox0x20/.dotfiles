#!/usr/bin/env bash
# Delete old system and home generations and free disk space. Deleted
# generations can't be booted or rolled back to. The current one is always kept.
#
# Usage: clean.sh [days]
#   days  delete generations older than this (default 14)
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

days="${1:-14}"
case "$days" in
  -h | --help) show_help && exit ;;
esac
[[ "$days" =~ ^[1-9][0-9]*$ ]] || die "days must be a whole number above 0"
require_user

confirm "Delete generations older than $days days?" || exit 0
nix-collect-garbage --delete-older-than "${days}d"
sudo nix-collect-garbage --delete-older-than "${days}d"
# Remove the deleted generations from the boot menu
sudo /nix/var/nix/profiles/system/bin/switch-to-configuration boot
