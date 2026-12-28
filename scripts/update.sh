#!/usr/bin/env bash
# Update all packages: refresh flake.lock, build, show what changes, then ask
# before switching. If the build fails or you say no, flake.lock is put back.
# Otherwise the Rust toolchains are updated too, if rustup is installed.
#
# Usage: update.sh
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac
require_user
warn_untracked

tmp="$(mktemp -d)"
cp -- "$repo/flake.lock" "$tmp/flake.lock"
keep=no
finish() {
  if [[ "$keep" == no ]] && ! cmp -s "$tmp/flake.lock" "$repo/flake.lock"; then
    cp -- "$tmp/flake.lock" "$repo/flake.lock"
    echo "Restored the previous flake.lock. The system is unchanged."
  fi
  rm -rf -- "$tmp"
}
trap finish EXIT

# Whether the build matches the running system, apart from the recorded commit
# (system.configurationRevision), which changes with every commit
up_to_date() {
  local revision same
  [[ ./result -ef /run/current-system ]] && return
  revision="$(/run/current-system/sw/bin/nixos-version --configuration-revision 2> /dev/null)" || return
  [[ "$revision" =~ ^[0-9a-f]+(-dirty)?$ ]] || return
  # The path this configuration would have if built from the running commit
  same="$(nix eval --raw "$repo#nixosConfigurations.nixos" --apply "nixos:
    (nixos.extendModules {
      modules = [ { system.configurationRevision = nixos.pkgs.lib.mkForce \"$revision\"; } ];
    }).config.system.build.toplevel.outPath")" || return
  [[ "$same" == "$(readlink -f /run/current-system)" ]]
}

nix flake update --flake "$repo"

cd "$tmp"
nixos-rebuild build --flake "$flake"

# Compare with the running system, not the lock file: an earlier update may have
# changed flake.lock without being activated
if up_to_date; then
  keep=yes
  echo "The system is already up to date."
  update_rust
  exit
fi

echo
echo "Package changes:"
nix store diff-closures /run/current-system ./result
echo
confirm "Switch to the new version?" || exit 0

# From here the new lock file is what the system is built from
keep=yes
nixos-rebuild switch --flake "$flake" --sudo
update_rust
echo
echo "Updated. Commit flake.lock to keep a record of this version."
