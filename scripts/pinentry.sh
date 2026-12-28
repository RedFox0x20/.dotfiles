# shellcheck shell=bash
# Asks for GPG and SSH passwords: in a dialog on the desktop, or in the terminal
# when there is no desktop, such as on a text console or when logged in over SSH.
# Packaged in home/red/keys.nix, which sets PINENTRY_DIALOG and PINENTRY_TERMINAL.
#
# gpg-agent sets DISPLAY only if the program that needs the password has it.
# WAYLAND_DISPLAY says nothing, because it can come from gpg-agent itself.
# With X forwarding DISPLAY has a host name, and the dialog would open on the
# wrong computer.
#
# To always be asked in the terminal: export PINENTRY_USER_DATA=terminal
if [[ "${DISPLAY:-}" == :* && "${PINENTRY_USER_DATA:-}" != terminal ]]; then
  exec "$PINENTRY_DIALOG" "$@"
fi
exec "$PINENTRY_TERMINAL" "$@"
