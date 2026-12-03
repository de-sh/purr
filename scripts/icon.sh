#!/bin/sh
# Renders assets/logo.svg, the one Purr mark, into every place it shows:
#   assets/AppIcon.icns         app icon (black cat on a white tile)
#   assets/MenuBar*.pdf         menu bar template images (idle, purring)
#   site/index.html (inline mark), site/logo.svg, favicon.svg, apple-touch-icon.png, og.png
# Needs Inkscape. Run after a change to the logo, and commit the results.
set -eu
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
VIEWBOX=$(sed -n 's/.*<svg [^>]*viewBox="\([^"]*\)".*/\1/p' assets/logo.svg)
BODY=$(sed -e '1d' -e '$d' assets/logo.svg)            # everything inside <svg>…</svg>
IDLE=$(printf '%s\n' "$BODY" | sed 's/<g id="waves"/<g id="waves" display="none"/')

# Wraps the mark (arg 2) in a canvas: $1 = extra SVG drawn under it, $3 = x y w h of the mark.
wrap() { printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">%s<svg x="%s" y="%s" width="%s" height="%s" viewBox="%s">%s</svg></svg>' \
  "$1" $3 "$VIEWBOX" "$2"; }

# App icon: macOS tile (824 px on 1024, radius 185) with a soft shadow.
TILE='<defs><filter id="s" x="-10%" y="-10%" width="120%" height="130%"><feGaussianBlur in="SourceAlpha" stdDeviation="14"/><feOffset dy="10"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 0.3 0"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs><rect x="100" y="100" width="824" height="824" rx="185" fill="#fff" filter="url(#s)"/>'
wrap "$TILE" "$BODY" "122 287 780 451" > "$TMP/icon.svg"
SET=$TMP/AppIcon.iconset && mkdir -p "$SET"
for size in 16 32 128 256 512; do
  inkscape "$TMP/icon.svg" -o "$SET/icon_${size}x${size}.png" -w $size -h $size 2>/dev/null
  inkscape "$TMP/icon.svg" -o "$SET/icon_${size}x${size}@2x.png" -w $((size * 2)) -h $((size * 2)) 2>/dev/null
done
iconutil -c icns "$SET" -o assets/AppIcon.icns

# Menu bar: vector PDFs, so they stay sharp at any scale. The app marks them as template images.
printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="%s">%s</svg>' "$VIEWBOX" "$IDLE" > "$TMP/idle.svg"
inkscape "$TMP/idle.svg" -o assets/MenuBar.pdf 2>/dev/null
inkscape assets/logo.svg -o assets/MenuBarPurring.pdf 2>/dev/null

# Website. index.html inlines the mark once (between its mark:start/end markers) and reuses it with <use>.
printf '%s\n' "$BODY" | grep -v '<title>' > "$TMP/body.svg"
awk -v f="$TMP/body.svg" '/mark:end/ { skip = 0 } !skip { print } /mark:start/ { while ((getline l < f) > 0) print l; skip = 1 }' \
  site/index.html > "$TMP/index.html" && mv "$TMP/index.html" site/index.html
cp assets/logo.svg site/logo.svg
inkscape "$TMP/icon.svg" -o site/apple-touch-icon.png -w 180 -h 180 2>/dev/null
printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="%s"><style>svg { color: #000 } @media (prefers-color-scheme: dark) { svg { color: #fff } }</style>%s</svg>' "$VIEWBOX" "$IDLE" > site/favicon.svg
wrap '<rect width="1024" height="1024" fill="#fff"/>' "$BODY" "152 260 720 416" > "$TMP/og.svg"
inkscape "$TMP/og.svg" -o site/og.png -w 600 -h 600 2>/dev/null
echo "rendered app icon, menu bar images and site images"
