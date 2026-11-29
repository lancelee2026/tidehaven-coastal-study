#!/bin/sh
# Optional re-import of the original compressed props. The decoded sources are included.
set -eu
cd "$(dirname "$0")/.."
mkdir -p web/conversion
cp -R art/inputs/northlight/basis web/conversion/
for n in corner-sofa open-book cappuccino-cup-and-saucer folded-wool-throw potted-houseplant blue-enamel-coffee-pot;do cp "art/inputs/northlight/models/$n.glb" web/conversion/;done
echo '<link rel="icon" href="data:,"><script type="module" src="./decode.js"></script>' > web/conversion/convert.html
./node_modules/.bin/esbuild tools/blender/decode-props.js --bundle --format=esm --outfile=web/conversion/decode.js
node tools/visual/props.cjs
