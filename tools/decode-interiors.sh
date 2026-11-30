#!/bin/sh
# Run the existing conversion page on port 4196 to unpack provider-compressed inputs.
set -eu
cd "$(dirname "$0")/.."
mkdir -p web/conversion
cp -R art/inputs/northlight/basis web/conversion/
[ "$#" -gt 0 ] || set -- coffee-table braided-oval-rug flatweave-kilim-rug sheer-linen-curtains-open short-hanging-vine table-lamp dried-flowers-in-jug
for name do
    cp "art/library/sources/$name/source.glb" "web/conversion/$name.glb"
done
echo '<link rel="icon" href="data:,"><script type="module" src="./decode.js"></script>' > web/conversion/convert.html
esbuild=./node_modules/.bin/esbuild
test -x "$esbuild" || esbuild=../node_modules/esbuild/bin/esbuild
"$esbuild" tools/blender/decode-props.js --bundle --format=esm --outfile=web/conversion/decode.js
node tools/visual/decode-interiors.cjs "$@"
