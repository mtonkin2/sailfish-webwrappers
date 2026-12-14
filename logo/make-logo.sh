#!/bin/sh
# Regenerates the runner logo: an app window (frame.svg) with the Nuvola "browser" globe
# (Nuvola_apps_browser.svg, David Vignoni, LGPL 2.1). Needs ImageMagick 7. Output is kept in git,
# so building the RPM doesn't need ImageMagick.
set -eu
cd "$(dirname "$(readlink -f "$0")")"
magick -background none -density 400 Nuvola_apps_browser.svg -resize 300x300 /tmp/ww-globe.png
magick -background none frame.svg /tmp/ww-frame.png
magick /tmp/ww-frame.png /tmp/ww-globe.png -geometry +196+196 -composite harbour-wrapperrunner-512.png
for s in 86 108 128 172 256; do
    magick harbour-wrapperrunner-512.png -filter Lanczos -resize ${s}x${s} harbour-wrapperrunner-$s.png
done
rm -f /tmp/ww-globe.png /tmp/ww-frame.png
