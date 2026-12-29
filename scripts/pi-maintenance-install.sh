#!/bin/sh
# This code was generated with AI (Claude by Anthropic). MIT License, see LICENSE and README.
# pi-maintenance-install.sh: weekly backup, logs kept on the SD card (trimmed daily) and a hardware
# watchdog for the Autodarts Pi.
#
# Run as root on the Pi:   sh pi-maintenance-install.sh
# Everything is saved with lbu, so it survives reboots. Re-running is safe.

set -e
[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }

cat > /usr/local/sbin/pi-backup <<'EOF'
#!/bin/sh
# pi-backup: archive everything that cannot be downloaded again to /data/backups: the scoreboard (players, history),
# sign-ins, the light plug's settings, the Tailscale identity, Autodarts, Tikka Vision's settings and the boot settings
# (all of /etc with them). It holds passwords and keys: keep copies private. Keeps the newest 5. They are on the same
# card as the originals, so copy them off it now and then:
#   scp root@<pi-address>:/data/backups/pi-backup-*.tar.gz .
umask 077
D=/data/backups
mkdir -p "$D"; chmod 700 "$D"
F="$D/pi-backup-$(date +%Y%m%d-%H%M).tar.gz"
cd / || exit 1
set --
for p in data/autodarts data/scoreboard data/scoreboard-auth data/lights data/tailscale \
         data/tikka-vision/config.toml data/tikka-vision/calibration.json data/tikka-vision/captures/refs \
         media/mmcblk0p1/config.txt media/mmcblk0p1/cmdline.txt media/mmcblk0p1/*.apkovl.tar.gz; do
  [ -e "$p" ] && set -- "$@" "$p"
done
# left out: what the lights installer builds again, and Tailscale's caches
tar czf "$F.part" --exclude data/lights/venv --exclude data/tailscale/files --exclude data/tailscale/derpmap.cached.json "$@" 2>/dev/null || [ $? -eq 1 ]
if ! tar tzf "$F.part" >/dev/null 2>&1; then
  rm -f "$F.part"; logger -t pi-backup "backup failed"; echo "Backup failed." >&2; exit 1
fi
mv "$F.part" "$F"
(cd "$D" && sha256sum "$(basename "$F")" > "$F.sha256")
ls -1t "$D"/pi-backup-*.tar.gz 2>/dev/null | tail -n +6 | while read -r old; do rm -f "$old" "$old.sha256"; done
echo "$F"
EOF

cat > /etc/periodic/weekly/pi-backup <<'EOF'
#!/bin/sh
exec /usr/local/sbin/pi-backup >/dev/null 2>&1
EOF

cat > /etc/periodic/daily/trim-logs <<'EOF'
#!/bin/sh
# Keep the logs from growing without limit: over 5 MB, the last 1 MB moves to NAME.1 and the log
# starts empty (the services write in append mode, so this is safe while they run).
for L in /data/logs/*.log /var/log/autodarts.log /var/log/lights.log; do
  if [ -f "$L" ] && [ "$(wc -c < "$L")" -gt 5242880 ]; then
    tail -c 1048576 "$L" > "$L.1" && : > "$L"
  fi
done
EOF

# Logs on the SD card, so they survive a reboot (/var/log is in RAM on a diskless Pi): the system and
# kernel log (rotated by syslogd at 1 MB, 3 old copies), Autodarts and the lights service.
mkdir -p /data/logs
sed -i 's|^SYSLOGD_OPTS=.*|SYSLOGD_OPTS="-t -O /data/logs/messages -s 1024 -b 3"|' /etc/conf.d/syslog
grep -q '^SYSLOGD_OPTS=' /etc/conf.d/syslog || echo 'SYSLOGD_OPTS="-t -O /data/logs/messages -s 1024 -b 3"' >> /etc/conf.d/syslog
rc-update add klogd boot >/dev/null 2>&1 || true
for svc in autodarts lights; do
  f=/etc/init.d/$svc
  [ -f "$f" ] || continue
  sed -i "s|/var/log/$svc.log|/data/logs/$svc.log|g" "$f"
  lbu include "$f"
done
lbu include /etc/conf.d/syslog

# Hardware watchdog: reboots the Pi if it hangs for 30 s. Closed cleanly on shutdown.
cat > /etc/local.d/watchdog.start <<'EOF'
#!/bin/sh
pgrep -x watchdog >/dev/null || watchdog -t 5 -T 30 /dev/watchdog
EOF
cat > /etc/local.d/watchdog.stop <<'EOF'
#!/bin/sh
pkill -x watchdog
EOF

chmod 755 /usr/local/sbin/pi-backup /etc/periodic/weekly/pi-backup /etc/periodic/daily/trim-logs \
          /etc/local.d/watchdog.start /etc/local.d/watchdog.stop
lbu include /usr/local/sbin/pi-backup /etc/periodic/weekly/pi-backup /etc/periodic/daily/trim-logs \
            /etc/local.d/watchdog.start /etc/local.d/watchdog.stop

/etc/local.d/watchdog.start
echo "Watchdog running: $(pgrep -x watchdog)"
/usr/local/sbin/pi-backup
lbu commit -d
echo "Done."
