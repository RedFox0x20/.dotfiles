#!/usr/bin/env bash
# Check the configuration without building or changing anything: evaluates the
# flake, then checks the formatting of Nix files and the scripts for mistakes.
#
# Usage: check.sh
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac
warn_untracked

cd "$repo"
echo "Evaluating the flake"
nix flake check --no-build --no-write-lock-file

# hardware-configuration.nix is generated, so its formatting doesn't matter
mapfile -t nix_files < <(git ls-files '*.nix' ':!*/hardware-configuration.nix')
echo "Checking formatting"
nix shell --inputs-from . nixpkgs#nixfmt --command nixfmt --check "${nix_files[@]}"

echo "Checking scripts"
nix shell --inputs-from . nixpkgs#shellcheck --command shellcheck -x -P scripts scripts/*.sh

echo "All checks passed."
