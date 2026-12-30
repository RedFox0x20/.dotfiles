# shellcheck shell=bash
# Run by the steam-gamemode user service (modules/home/steam.nix).
# Turns GameMode on for every game Steam starts. Steam runs each game under
# "reaper SteamLaunch AppId=<id> -- <game>", which lives as long as the game.
# GameMode turns itself off after the registered process exits.
interval=2
known=" "

while true; do
  current=" "
  while read -r pid; do
    [[ -n $pid ]] || continue
    if [[ $known != *" $pid "* ]]; then
      # -r is a toggle, so check first: this service may have been restarted
      # while a game was running.
      if ! status=$(gamemoded "-s$pid"); then
        echo "Could not ask GameMode about process $pid; trying again." >&2
        continue
      fi
      if [[ $status != *registered* || $status == *"not registered"* ]]; then
        if ! gamemoded "-r$pid"; then
          echo "Could not turn on GameMode for process $pid; trying again." >&2
          continue
        fi
      fi
      echo "GameMode is on for Steam process $pid."
    fi
    current+="$pid "
  done < <(pgrep -u "$UID" -f '^[^ ]*/reaper SteamLaunch AppId=' || true)
  known=$current
  sleep "$interval"
done
