#!/bin/sh
# Renders the page's hero as share images, at 2x. Needs Google Chrome.
#   site/og.png          link preview (LinkedIn, Slack, ...): index.html?og at 1200 x 627
#   dist/purr-story.png  Instagram story: index.html?story at 1080 x 1920
set -eu
cd "$(dirname "$0")/.."
CHROME=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}
shot() { "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
  --blink-settings=preferredColorScheme=1 --window-size="$1" --screenshot="$PWD/$2" "file://$PWD/site/index.html?$3" 2>/dev/null; }
mkdir -p dist
shot 1200,627 site/og.png og
shot 540,960 dist/purr-story.png story
echo "wrote site/og.png and dist/purr-story.png"
