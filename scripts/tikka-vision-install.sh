#!/bin/sh
# This code was generated with AI (Claude by Anthropic). MIT License, see LICENSE and README.
# tikka-vision-install.sh: Tikka Vision, a camera scoring service, as an alternative to Autodarts on the Pi.
#
# Run as root:   sh tikka-vision-install.sh
#
# Installs Tikka Vision (github.com/teemusaila/Tikka-Vision) to /data/tikka-vision and adds:
#   - an OpenRC service "tikka-vision" on port 3181 (not started or enabled here),
#   - the "tikka-vision" command and "board-engine", which switches between the two programs.
# Autodarts and Tikka Vision both want the cameras, so only one runs at a time:
#   board-engine tikka-vision      stop Autodarts, start Tikka Vision (and point the scoreboard and lights at it)
#   board-engine autodarts    and back
#   board-engine              show which one is active
#   tk                        the Tikka Vision console (performance, board, calibration, settings, log); "ad" opens it too when Tikka Vision is active
# The scoreboard, the games, the lights and the boot calibration keep working with either one: Tikka Vision
# answers on the same API routes as Autodarts.
#
# Needs only Alpine packages (py3-numpy, py3-opencv), nothing is compiled and no pip is used. The Tikka Vision
# source comes from /tmp/tikka-vision-src.tar.gz if you have put one there, else from GitHub
# (TIKKA_VISION_URL, default the main branch of teemusaila/Tikka-Vision).
# Re-running updates the code and keeps config.toml and the calibration.

set -e
[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }
grep -q ' /data ' /proc/mounts || { echo "/data is not mounted."; exit 1; }

DIR=/data/tikka-vision
URL=${TIKKA_VISION_URL:-https://github.com/teemusaila/Tikka-Vision/archive/refs/heads/main.tar.gz}

echo "== Packages (Alpine's own numpy and OpenCV)"
apk add -q python3 py3-numpy py3-opencv v4l-utils ssl_client ca-certificates
apk cache -q sync 2>/dev/null || true   # packages come back from this cache at boot
python3 -c 'import cv2, numpy, tomllib' || { echo "OpenCV or NumPy does not import."; exit 1; }


# The service runs as the same user as Autodarts; make it if Autodarts was never installed here.
grep -q '^autodarts:' /etc/group || addgroup -g 1000 autodarts 2>/dev/null || addgroup autodarts
id autodarts >/dev/null 2>&1 || adduser -D -h /data/autodarts -s /bin/sh -G autodarts autodarts
addgroup autodarts video >/dev/null 2>&1 || true
mkdir -p /data/autodarts        # the boot calibration's off switch lives here
grep -qx uvcvideo /etc/modules || echo uvcvideo >> /etc/modules
modprobe uvcvideo 2>/dev/null || true

echo "== Tikka Vision code to $DIR"
mkdir -p "$DIR" /data/logs
T=$(mktemp -d)
if [ -f /tmp/tikka-vision-src.tar.gz ]; then
  tar -xzf /tmp/tikka-vision-src.tar.gz -C "$T"
else
  wget -qO "$T/src.tar.gz" "$URL" || { echo "Could not download $URL (is the Pi online?)."; exit 1; }
  tar -xzf "$T/src.tar.gz" -C "$T"
fi
SRC=$(find "$T" -maxdepth 4 -type d -path '*/src/tikka_vision' | head -1)
[ -n "$SRC" ] || { echo "No src/tikka_vision in the archive."; exit 1; }
rm -rf "$DIR/src.new"; mkdir -p "$DIR/src.new"
cp -r "$SRC" "$DIR/src.new/tikka_vision"
rm -rf "$DIR/src"; mv "$DIR/src.new" "$DIR/src"
EX=$(dirname "$(dirname "$SRC")")/config.example.toml
[ -f "$EX" ] && cp "$EX" "$DIR/config.example.toml"
rm -rf "$T"
mkdir -p "$DIR/captures"

cat > /usr/local/bin/tikka-vision <<'EOF'
#!/bin/sh
# tikka-vision: command line of the Tikka Vision scoring service (config in /data/tikka-vision/config.toml)
export PYTHONPATH=/data/tikka-vision/src
cd /data/tikka-vision || exit 1
for a in "$@"; do
  if [ "$a" = autocalibrate ] && [ -w /data/lights/mode ]; then   # calibration needs the board lit
    prev=$(cat /data/lights/mode); [ "$prev" = off ] || prev=auto; echo on > /data/lights/mode; touch /data/lights/ping 2>/dev/null; sleep 5
    python3 -m tikka_vision.cli --config /data/tikka-vision/config.toml "$@"; rc=$?
    echo "$prev" > /data/lights/mode; touch /data/lights/end 2>/dev/null     # LEDs off again
    exit $rc
  fi
done
exec python3 -m tikka_vision.cli --config /data/tikka-vision/config.toml "$@"
EOF
chmod 755 /usr/local/bin/tikka-vision

echo "== Config"
if [ ! -f "$DIR/config.toml" ]; then
  # One camera entry per USB camera found, by USB port (cameras of one model are told apart only by the port).
  CAMS=$(/usr/local/bin/tikka-vision cameras 2>/dev/null | sed -n 's/^\(usb:[^ ]*\) .*/\1/p')
  N=$(echo "$CAMS" | grep -c . || true)
  {
    echo "# Tikka Vision on the Pi. Calibration and reference pictures live next to this file."
    echo 'calibration_file = "/data/tikka-vision/calibration.json"'
    echo 'references_dir = "/data/tikka-vision/captures/refs"'
    echo "loop_fps = 30"
    [ "$N" = 3 ] && echo "ring_spacing = 120     # three cameras evenly around the board: calibrated together, no hints"
    echo
    echo "[server]"
    echo 'host = "127.0.0.1"     # no login on this API: only programs on the Pi reach it; the scoreboard page goes through its signed-in CGI'
    echo "port = 3181"
    i=0
    for c in $CAMS; do
      echo
      echo "[[cameras]]"
      echo "id = \"cam$i\""
      echo "device = \"$c\""
      i=$((i + 1))
    done
  } > "$DIR/config.toml"
  echo "Wrote $DIR/config.toml with $N camera(s):"; grep device "$DIR/config.toml" || echo "  (none found: plug the cameras in and edit the file)"
else
  echo "Keeping $DIR/config.toml"
  # Earlier installs listened on every interface. The API has no login, so close it to the network.
  if grep -q '^host = "0.0.0.0"' "$DIR/config.toml"; then
    sed -i 's/^host = "0.0.0.0".*/host = "127.0.0.1"     # no login on this API: only programs on the Pi reach it/' "$DIR/config.toml"
    echo "  host changed to 127.0.0.1 (restart tikka-vision to apply)"
  fi
fi
# Exposure is set by cam-setup (keepalive-install.sh) whenever a camera appears, for both programs.
chown -R autodarts:autodarts "$DIR"
checkpath -f -o autodarts:autodarts -m 0644 /data/logs/tikka-vision.log 2>/dev/null || { : > /data/logs/tikka-vision.log; chown autodarts:autodarts /data/logs/tikka-vision.log; }

echo "== Service"
cat > /etc/init.d/tikka-vision <<'EOF'
#!/sbin/openrc-run

name="tikka-vision"
description="Tikka Vision camera scoring service"
command="/usr/bin/python3"
command_args="-m tikka_vision.cli --config /data/tikka-vision/config.toml run"
command_user="autodarts:autodarts"
directory="/data/tikka-vision"
supervisor="supervise-daemon"
supervise_daemon_args="--env PYTHONPATH=/data/tikka-vision/src --env HOME=/data/tikka-vision"
respawn_delay=5
respawn_max=0
output_log="/data/logs/tikka-vision.log"
error_log="/data/logs/tikka-vision.log"

start_pre() {
    checkpath -f -o autodarts:autodarts -m 0644 /data/logs/tikka-vision.log
}

depend() {
    need net localmount
    after chronyd
}
EOF
chmod 755 /etc/init.d/tikka-vision

cat > /usr/local/sbin/board-engine <<'EOF'
#!/bin/sh
# board-engine: which program reads the cameras: autodarts or tikka-vision. Only one can.
#   board-engine              show it
#   board-engine tikka-vision      switch to Tikka Vision   (port 3181)
#   board-engine autodarts    switch to Autodarts (port 3180)
SETTINGS=/data/scoreboard/data/settings
LCONF=/data/lights/config.json
[ "$(id -u)" = 0 ] || { echo "Run as root."; exit 1; }
cur() { e=$(sed -n 's/^BOARD_ENGINE=//p' "$SETTINGS" 2>/dev/null | head -1); echo "${e:-autodarts}"; }
set_setting() {   # key value
  { grep -v "^$1=" "$SETTINGS" 2>/dev/null; echo "$1=$2"; } > /tmp/be.$$ && cat /tmp/be.$$ > "$SETTINGS"; rm -f /tmp/be.$$
}
case "$1" in
  "") echo "board engine: $(cur)"
      for s in autodarts tikka-vision; do printf '  %-13s ' "$s"; rc-service "$s" status 2>&1 | sed 's/.*status: //'; done ;;
  autodarts|tikka-vision)
      new=$1
      if [ "$new" = tikka-vision ]; then old=autodarts; port=3181; else old=tikka-vision; port=3180; fi
      [ -x "/etc/init.d/$new" ] || { echo "$new is not installed."; exit 1; }
      if [ -s /data/scoreboard/data/lock ] && [ "$2" != -f ]; then
        echo "A game is in progress ($(cut -d' ' -f2 /data/scoreboard/data/lock) holds the board). End it first, or: board-engine $new -f"; exit 1
      fi
      echo "Stopping $old, starting $new on port $port"
      rc-service "$old" stop >/dev/null 2>&1
      rc-update del "$old" default >/dev/null 2>&1
      sleep 2                                   # the cameras are released
      rc-update add "$new" default >/dev/null 2>&1
      rc-service "$new" start >/dev/null 2>&1
      set_setting BOARD_ENGINE "$new"
      set_setting BOARD_PORT "$port"
      if [ -f "$LCONF" ] && grep -q '"api"' "$LCONF"; then      # the lights follow the board's state
        sed -i "s#\"api\": *\"[^\"]*\"#\"api\": \"http://127.0.0.1:$port/api/state\"#" "$LCONF"
      fi
      lbu commit -d >/dev/null 2>&1
      sleep 3; rc-service "$new" status 2>&1 | sed 's/.*status: /  /'
      if [ "$new" = tikka-vision ]; then
        echo "Next: with the board empty and lit, run   darts-calibrate   (or press Calibrate in the scoreboard's Settings)."
        echo "      With three cameras in a ring, throw ONE dart at the 20 afterwards and press Set orientation."
      fi ;;
  *) echo "usage: board-engine [autodarts|tikka-vision] [-f]"; exit 1 ;;
esac
EOF
chmod 755 /usr/local/sbin/board-engine

# "tk" opens the Tikka Vision console, like "ad" does for Autodarts; when Tikka Vision is the board engine "ad" opens it too.
cat > /etc/profile.d/tk.sh <<'EOF'
alias tk='tikka-vision console'
[ "$(sed -n 's/^BOARD_ENGINE=//p' /data/scoreboard/data/settings 2>/dev/null | head -1)" = tikka-vision ] && alias ad='tikka-vision console'
EOF

echo "== Saving"
lbu include /etc/init.d/tikka-vision /usr/local/bin/tikka-vision /usr/local/sbin/board-engine /etc/profile.d/tk.sh
lbu commit -d
if rc-service tikka-vision status >/dev/null 2>&1; then      # an update: the running service still has the old code
  rc-service tikka-vision restart >/dev/null 2>&1
  echo "Tikka Vision restarted with the new code."
fi
echo
echo "Installed. Active engine: $(/usr/local/sbin/board-engine | head -1)"
rc-service tikka-vision status >/dev/null 2>&1 || echo "Tikka Vision is not started. Switch with: board-engine tikka-vision"
