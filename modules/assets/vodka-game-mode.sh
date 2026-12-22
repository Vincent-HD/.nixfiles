# usage: vodka-game-mode GAME_PID SERVICE...
# Runs in its own systemd unit, so the desktop comes back even when the game is killed.
game_pid=$1
shift

# Only restart applications that were running when gameplay began.
stopped_services=()
restore_handy=false
restore_background_apps() {
  if [ "${#stopped_services[@]}" -gt 0 ]; then
    systemctl --user start "${stopped_services[@]}" || true
  fi
  if "$restore_handy" && ! pgrep -u "$UID" -x handy >/dev/null; then
    systemd-run --user --collect --quiet handy --start-hidden || true
  fi
}
trap restore_background_apps EXIT

for service in "$@"; do
  if systemctl --user is-active --quiet "$service"; then
    stopped_services+=("$service")
    systemctl --user stop "$service" || true
  fi
done
if pkill -u "$UID" -x handy; then
  restore_handy=true
fi

tail --pid="$game_pid" -f /dev/null
