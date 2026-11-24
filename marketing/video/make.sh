#!/bin/bash
# Makes the Ejectr showcase video, thumbnail and README GIF from a real recording of the app.
#
#   marketing/video/make.sh
#
# 1. Mounts a small disk image named "USB" with a video on it, opens the video in QuickTime Player.
# 2. Opens Ejectr's panel in a window and records only that window while a script clicks
#    Eject, then "Quit QuickTime Player". Nothing else on the screen is recorded.
# 3. Generates the music and UI sounds, renders the video with Remotion, and makes the GIF with ffmpeg.
#
# Needs: Ejectr installed in /Applications (Scripts/build.sh), ffmpeg, node, and Accessibility +
# Screen Recording for the terminal. QuickTime Player must not be running (the script quits it).
set -euo pipefail
cd "$(dirname "$0")"
VIDEO=$PWD
RAW=$VIDEO/raw
PUB=$VIDEO/remotion/public
mkdir -p "$RAW" "$PUB" out

if pgrep -x "QuickTime Player" >/dev/null; then
  echo "QuickTime Player is open. Close it first: the demo quits it." >&2
  exit 1
fi
if [[ -d /Volumes/USB ]]; then
  echo "A volume named USB is already mounted. Eject it first." >&2
  exit 1
fi

ax() { osascript -e "tell application \"System Events\" to tell process \"Ejectr\" to $1"; }
now() { python3 -c 'import time; print(time.time())'; }

# 1. Demo drive with a short video on it.
rm -f "$RAW/usb.dmg"
hdiutil create -size 40m -fs APFS -volname USB "$RAW/usb.dmg" -quiet
hdiutil attach "$RAW/usb.dmg" -quiet
ffmpeg -v error -y -f lavfi -i "testsrc2=size=1280x720:rate=30" -t 4 -pix_fmt yuv420p /Volumes/USB/holiday.mov
open -a "QuickTime Player" /Volumes/USB/holiday.mov
sleep 3
osascript -e 'tell application "QuickTime Player" to set bounds of front window to {40, 500, 520, 800}' || true

# 2. Ejectr in a window at a fixed spot. Wait for it to show the drive.
pkill -x Ejectr || true
sleep 1
open /Applications/Ejectr.app --args --window
sleep 2
ax 'set position of window 1 to {560, 200}'
osascript -e 'tell application "Ejectr" to activate'
sleep 1
# In --window mode the panel keeps one size in every state; record exactly that window.
X=560; Y=200
read -r W H <<< "$(ax 'get size of window 1' | tr -d ',')"
rm -f "$RAW/take.mov"
screencapture -x -v -V 12 -R$X,$Y,$W,$H "$RAW/take.mov" &
REC=$!
T0=$(now)
sleep 1.5
CLICK1=$(now); ax 'click button 1 of group 1 of window 1' >/dev/null   # Eject
sleep 4
CLICK2=$(now); ax 'click button 2 of group 1 of window 1' >/dev/null   # Quit QuickTime Player
wait $REC
ls /Volumes/USB >/dev/null 2>&1 && { echo "USB is still mounted: the take failed." >&2; exit 1; }
python3 - "$T0" "$CLICK1" "$CLICK2" "$W" "$H" > "$PUB/take.json" <<'EOF'
import json, sys
t0, c1, c2, w, h = map(float, sys.argv[1:])
print(json.dumps({"eject": round(c1 - t0, 2), "quit": round(c2 - t0, 2), "w": w, "h": h}))
EOF
cp "$RAW/take.mov" "$PUB/take.mov"
rm -f "$RAW/usb.dmg"

# 3. Sound, render, GIF.
python3 audio/make-audio.py "$PUB" >/dev/null
cp ../../assets/logo.png "$PUB/logo.png"
cd remotion
[[ -d node_modules ]] || npm ci --silent
npx remotion render Showcase ../out/ejectr-showcase.mp4 --log=error
npx remotion still Thumbnail ../out/ejectr-thumbnail.png --log=error
cd ..
ffmpeg -v error -y -i out/ejectr-showcase.mp4 \
  -vf "fps=20,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=sierra2_4a" \
  out/ejectr-demo.gif
cp out/ejectr-demo.gif ../../assets/demo.gif
cp out/ejectr-thumbnail.png ../../assets/video-thumbnail.png
ls -lh out
