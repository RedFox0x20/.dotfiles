# shellcheck shell=bash
# Asks questions from ssh. On the desktop the passphrase of a key is asked for in
# the window of Key Manager, or in the terminal if that fails. The rest is asked in
# the same way as by the agent of GnuPG (pinentry.sh). ssh runs this whenever there
# is a desktop, and git runs it for HTTPS logins.
# The question is the argument, and the answer goes to the output. Packaged in
# home/red/keys.nix, which sets PINENTRY.
#
# pinentry is never told how to save a password, so it doesn't offer to.
question="${1:-Password}"

# Lets pinentry ask in the terminal when there is no desktop
terminal=()
if { : < /dev/tty; } 2> /dev/null; then
  terminal=("OPTION ttyname=/dev/tty" "OPTION ttytype=${TERM:-dumb}")
fi

# Runs pinentry with the question and one more command, and prints its replies
ask() {
  local text="$question"
  text="${text//%/%25}"
  text="${text//$'\r'/}"
  text="${text//$'\n'/%0A}"
  printf '%s\n' "${terminal[@]}" "SETTITLE SSH" "SETDESC $text" "$@" BYE | "$PINENTRY"
}

# pinentry reports a cancelled dialog as ERR
confirm() {
  local replies
  replies="$(ask "SETOK Yes" "SETCANCEL No" CONFIRM)" || return 1
  ! grep -q '^ERR ' <<< "$replies"
}

case "${SSH_ASKPASS_PROMPT:-}" in
  confirm)
    confirm
    exit
    ;;
  none) # only information, such as "touch your security key"
    notify-send "SSH" "$question" 2> /dev/null || echo "$question" >&2
    exit
    ;;
esac

# An unknown server
if [[ "$question" == *"(yes/no"* ]]; then
  confirm || exit 1
  echo yes
  exit
fi

# Asks for the passphrase of a key in the window of Key Manager. Fails if there is
# no such window, and ends the script when the user has answered or cancelled.
ask_key_manager() {
  # The same conditions as for the dialog in pinentry.sh
  [[ "${DISPLAY:-}" == :* && "${PINENTRY_USER_DATA:-}" != terminal ]] || return 1
  command -v keymanager > /dev/null || return 1

  local key="$1" file fingerprint errors passphrase reason
  key="${key%: }"
  key="${key#[\'\"]}"
  key="${key%[\'\"]}"
  file="$key"
  key="${key/#"$HOME"\//\~/}"
  # Works without the passphrase. Prints the size, the fingerprint and more.
  fingerprint="$(ssh-keygen -lf "$file" 2> /dev/null | cut -d ' ' -f 2)" || true
  errors="$(mktemp)"
  # An internal command of Key Manager, so an update can change this format
  if passphrase="$(
    jq -n --arg name "$key" --arg fingerprint "${fingerprint:-unknown}" \
      '{ Passphrase: { subject: "Ssh", name: $name, fingerprint: $fingerprint, purpose: "unknown" } }' |
      keymanager agent ask 2> "$errors"
  )"; then
    rm -f -- "$errors"
    printf '%s\n' "$passphrase"
    exit 0
  fi
  # It also fails when cancelled, but then without an error
  if reason="$(grep -m1 '^error' "$errors")"; then
    rm -f -- "$errors"
    logger -t ssh-askpass -p user.warning \
      "Key Manager could not ask, using the terminal: $reason" || true
    notify-send "SSH" "Key Manager could not ask for the password of $key. Answer in the terminal, if there is one." \
      2> /dev/null || true
    export PINENTRY_USER_DATA=terminal # for pinentry.sh
    return 1
  fi
  rm -f -- "$errors"
  exit 1
}

# Not when choosing a passphrase, which may be empty, or for a hardware token
case "$question" in
  *"(empty for no passphrase)"* | *"PKCS#11"*) ;;
  "Enter passphrase for key "*) ask_key_manager "${question#Enter passphrase for key }" || true ;;
  "Enter passphrase for "*) ask_key_manager "${question#Enter passphrase for }" || true ;;
  "Bad passphrase, try again for "*) ask_key_manager "${question#Bad passphrase, try again for }" || true ;;
esac

replies="$(ask "SETPROMPT Password:" GETPIN)" || exit 1
if grep -q '^ERR ' <<< "$replies"; then
  exit 1
fi
password="$(sed -n 's/^D //p' <<< "$replies")"
password="${password//%0D/$'\r'}"
password="${password//%0A/$'\n'}"
password="${password//%25/%}"
printf '%s\n' "$password"
