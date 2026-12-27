#!/usr/bin/env bash
# Fix a home-manager activation that failed because existing files are in the
# way ("would be clobbered"). Renames the files listed by the last attempt to
# <name>.old-<time>, then activates again. Deletes nothing.
#
# Usage: fix-home-conflicts.sh
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

case "${1:-}" in
  "") ;;
  -h | --help) show_help && exit ;;
  *) die "unknown argument '$1' (see --help)" ;;
esac
require_user

service="home-manager-$USER.service"
if ! systemctl is-failed --quiet "$service"; then
  echo "$service has not failed; nothing to fix."
  exit
fi

# Only the last attempt: files from earlier ones may be fine by now
id="$(systemctl show -p InvocationID --value "$service")"
[[ -n "$id" ]] || die "no log found for the last attempt. Try: journalctl -u $service -b"
log="$(journalctl "_SYSTEMD_INVOCATION_ID=$id" -o cat --no-pager)"

files=()
while IFS= read -r file; do
  if [[ -e "$file" || -L "$file" ]]; then
    files+=("$file")
  fi
done < <(sed -n "s/.*Existing file '\([^']*\)' would be clobbered.*/\1/p" <<< "$log" | sort -u)

if ((${#files[@]} == 0)); then
  echo "$log"
  die "$service failed, but not because of files in the way. Its log is above."
fi

echo "These files are in the way:"
printf '  %s\n' "${files[@]}"
confirm "Rename them and activate again?" || die "stopped; nothing was changed"

suffix="old-$(date +%Y%m%d-%H%M%S)"
for file in "${files[@]}"; do
  [[ ! -e "$file.$suffix" ]] || die "$file.$suffix already exists"
  mv -v -- "$file" "$file.$suffix"
done

echo "Activating"
if ! sudo systemctl restart "$service"; then
  die "activation failed again. See: journalctl -u $service -b"
fi
echo "Done. Log out and back in to use the new settings."
