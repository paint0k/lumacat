#!/bin/bash
# dmg.sh <arm64|x64>   out/Lumacat.app → out/Lumacat-mac-<arch>.dmg
set -euo pipefail
rm -rf out/d; mkdir out/d; ditto out/Lumacat.app out/d/Lumacat.app; ln -s /Applications out/d/Applications
cp "$(dirname $0)/howto.txt" "out/d/처음 여는 방법 (How to open).txt"
for i in 1 2 3; do hdiutil create -volname "Lumacat" -srcfolder out/d -ov -format ULFO out/Lumacat-mac-$1.dmg && break; sleep 5; done; rm -rf out/d; ls -la out; shasum -a 256 out/*.dmg | tee out/sha-$1.txt
