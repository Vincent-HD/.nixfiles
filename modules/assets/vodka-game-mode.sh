# Only restart applications that were running when gameplay began.
restore_sunshine=false
restore_handy=false
restore_background_apps() {
  if "$restore_sunshine"; then
    systemctl --user start sunshine.service || true
  fi
  if "$restore_handy" && ! pgrep -u "$UID" -x handy >/dev/null; then
    systemd-run --user --collect --quiet handy --start-hidden || true
  fi
}
trap restore_background_apps EXIT

if systemctl --user is-active --quiet sunshine.service; then
  systemctl --user stop sunshine.service && restore_sunshine=true
fi
if pkill -u "$UID" -x handy; then
  restore_handy=true
fi
