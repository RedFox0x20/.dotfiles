#!/usr/bin/env bash
# Rebuild the system and home configuration from this repository.
#
# Usage: rebuild.sh [switch|boot|test|build]
#   switch  apply now and at every boot (default)
#   boot    apply at the next boot
#   test    apply now, but not after a reboot
#   build   only check that it builds
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

action="${1:-switch}"
case "$action" in
  -h | --help) show_help && exit ;;
  switch | boot | test | build) ;;
  *) die "unknown action '$action' (see --help)" ;;
esac
require_user
warn_untracked

if [[ "$action" == build ]]; then
  # nixos-rebuild leaves a "result" link in the current directory
  tmp="$(mktemp -d)"
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  nixos-rebuild build --flake "$flake"
else
  # Evaluates as you; only the activation runs as root
  nixos-rebuild "$action" --flake "$flake" --sudo
fi
