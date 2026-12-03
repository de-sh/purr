#!/bin/sh
# Renders site/og.png, the link preview for LinkedIn, Slack and the like: the page's hero, as
# index.html?og draws it, at 2x of the 1200 x 627 size LinkedIn shows. Needs Google Chrome.
set -eu
cd "$(dirname "$0")/.."
CHROME=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
  --blink-settings=preferredColorScheme=1 --window-size=1200,627 \
  --screenshot="$PWD/site/og.png" "file://$PWD/site/index.html?og" 2>/dev/null
echo "wrote site/og.png"
