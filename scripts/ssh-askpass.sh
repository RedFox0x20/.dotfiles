# shellcheck shell=bash
# Shows questions from ssh in the same dialog GPG uses. ssh runs this when there
# is no terminal, with the question as argument, and reads the answer from the
# output. Packaged in home/red/keys.nix, which sets PINENTRY.
#
# pinentry is never told how to save a password, so it doesn't offer to.
question="${1:-Password}"

# Runs pinentry with the question and one more command, and prints its replies
ask() {
  local text="$question"
  text="${text//%/%25}"
  text="${text//$'\r'/}"
  text="${text//$'\n'/%0A}"
  printf '%s\n' "SETTITLE SSH" "SETDESC $text" "$@" BYE | "$PINENTRY"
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
    notify-send "SSH" "$question"
    exit
    ;;
esac

# An unknown server
if [[ "$question" == *"(yes/no"* ]]; then
  confirm || exit 1
  echo yes
  exit
fi

replies="$(ask "SETPROMPT Password:" GETPIN)" || exit 1
if grep -q '^ERR ' <<< "$replies"; then
  exit 1
fi
password="$(sed -n 's/^D //p' <<< "$replies")"
password="${password//%0D/$'\r'}"
password="${password//%0A/$'\n'}"
password="${password//%25/%}"
printf '%s\n' "$password"
