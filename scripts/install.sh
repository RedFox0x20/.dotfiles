#!/usr/bin/env bash
# First-time setup on a machine that already runs NixOS. Checks the hardware
# configuration, builds everything, and activates it for the next boot.
# Also updates the Rust toolchains, if rustup is already installed.
# Never partitions or formats disks.
#
# Usage: install.sh
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac
require_user

# The configuration only has this account, and sets no password for it
user=red
[[ "$(id -un)" == "$user" ]] ||
  die "run this as '$user', the account in hosts/nixos/default.nix (you are $(id -un))"
read -r _ password_status _ < <(passwd -S) || true
[[ "${password_status:-}" == P ]] ||
  die "'$user' has no usable password, so you couldn't log in after the reboot. Set one with: passwd"

[[ -e /etc/NIXOS ]] || die "this machine doesn't run NixOS"
command -v git > /dev/null || die "git is needed first: nix-shell -p git"
[[ "$repo" -ef "$HOME/.dotfiles" ]] ||
  die "the repository must be at ~/.dotfiles, because the desktop config is linked from there (it is at $repo)"

# Works before flakes are enabled system-wide
export NIX_CONFIG="experimental-features = nix-command flakes"

# 1. Hardware: every disk in the config must exist, and / must be the right one
hardware="$repo/hosts/nixos/hardware-configuration.nix"
mapfile -t uuids < <(grep -oP '(?<=/dev/disk/by-uuid/)[^"]+' "$hardware")
problems=()
for uuid in "${uuids[@]}"; do
  [[ -e "/dev/disk/by-uuid/$uuid" ]] || problems+=("disk $uuid is not in this machine")
done
root_uuid="$(findmnt -no UUID /)"
grep -qF "/dev/disk/by-uuid/$root_uuid\"" "$hardware" ||
  problems+=("the running system's disk $root_uuid is not in the configuration")

if ((${#problems[@]} > 0)); then
  echo "hardware-configuration.nix doesn't match this machine:"
  printf '  %s\n' "${problems[@]}"
  echo "Regenerating detects mounted disks only, so mount /steam first."
  confirm "Regenerate it now?" || die "stopped; nothing was changed"
  new="$(mktemp)"
  nixos-generate-config --show-hardware-config > "$new"
  cp -- "$hardware" "$hardware.old"
  cp -- "$new" "$hardware"
  rm -- "$new"
  echo "Done. The previous version is in $hardware.old"
  grep -qF '"/steam"' "$hardware" ||
    die "/steam was not detected. Mount it and run this again, or remove the /steam line from hosts/nixos/default.nix"
else
  echo "Disks match hardware-configuration.nix."
fi

# 2. Build, then activate for the next boot
warn_untracked
nixos-rebuild boot --flake "$flake" --sudo

# 3. Rust toolchains from an earlier setup. On a new machine, the rust-setup
# service installs the latest version after the reboot.
update_rust

# 4. The old standalone home-manager would shadow the programs in the new setup.
# Done last, because this session uses it until you reboot.
if nix profile list 2> /dev/null | grep -q home-manager-path; then
  echo
  echo "The old standalone home-manager profile is still installed."
  echo "The new setup replaces it. Its programs disappear from this session until you reboot."
  if confirm "Remove it?"; then
    nix profile remove home-manager-path
  else
    echo "Remove it later with: nix profile remove home-manager-path"
  fi
fi

cat << 'EOF'

Ready. Next:
  1. Reboot. The old system stays available in the boot menu.
  2. Run: tailscale up --operator=red --advertise-exit-node
  3. To sign commits, create or import a GPG key in Key Manager and choose it for git
  4. For GitHub over SSH, set up a key and the host (see Install in README.md)
EOF
