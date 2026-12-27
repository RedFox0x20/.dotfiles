#!/usr/bin/env bash
# Go back to the previous generation of the system and home configuration.
# Files in this repository stay as they are, so fix them before rebuilding.
#
# Usage: rollback.sh
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac
require_user

nixos-rebuild list-generations | head -n 6
echo
confirm "Switch to the generation before the current one?" || exit 0
nixos-rebuild switch --rollback --sudo
