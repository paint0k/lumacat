#!/bin/bash
# assemble.sh <arm64|x64> <payload> <tools from ffbuild> <windows resources folder (models)>   → Lumacat.app + dmg in ./out
set -euo pipefail
A=$1; P=$2; F=$3; W=$4; V=$(cat $P/VERSION); EL=33.4.11; mkdir -p out pk ort; HERE=$(cd $(dirname $0); pwd)
npm init -y >/dev/null; npm i --silent --no-audit --no-fund @electron/packager@18 playwright >/dev/null
mkdir -p pk/res/{ffmpeg,ortn}; cp $F/ffmpeg/* pk/res/ffmpeg/; cp $P/imgdec-$A.node pk/res/ffmpeg/imgdec.node; cp -R $F/whisper pk/res/whisper; cp -R $P/licenses pk/res/licenses; cp $F/FFmpeg-LICENSE.txt pk/res/licenses/; cp -R $P/mcp pk/res/mcp; cp -R "$W/models" pk/res/models; cp $P/cmpo.icns pk/res/
# onnxruntime: the last version with an Intel Mac build is 1.23
O=1.31.1; [ $A = x64 ] && O=1.23.2; for m in node common; do mkdir -p pk/res/ortn/ort-$m; npm pack --silent onnxruntime-$m@$O --pack-destination ort >/dev/null; tar xzf ort/onnxruntime-$m-$O.tgz -C pk/res/ortn/ort-$m --strip-components 1; done
( cd pk/res/ortn/ort-node; for d in bin/napi-v*/*; do case $d in */darwin) ;; *) rm -rf $d;; esac; done; for d in bin/napi-v*/darwin/*; do [ $(basename $d) = $A ] || rm -rf $d; done; rm -rf script lib; grep -rl 'require("onnxruntime-common")' dist | xargs sed -i '' 's#require("onnxruntime-common")#require("../../ort-common")#' )
( cd pk/res/ortn/ort-node/bin/napi-v*/darwin/$A; ls -la; if [ -f libonnxruntime.1.dylib ] && [ ! -L libonnxruntime.1.dylib ]; then rm libonnxruntime.1.dylib; ln -s libonnxruntime.$O.dylib libonnxruntime.1.dylib; fi )
cat > pk.mjs <<'J'
import { packager } from '@electron/packager'; import fs from 'fs'; import path from 'path';
const [A, P, V, EL] = process.argv.slice(2); fs.mkdirSync('pk/empty', { recursive: true });
fs.writeFileSync('pk/empty/package.json', JSON.stringify({ name: 'lumacat', productName: 'Lumacat', version: V, main: 'boot-mac.js' }));
const r = await packager({ dir: 'pk/empty', prebuiltAsar: P + '/app.asar', name: 'Lumacat', platform: 'darwin', arch: A, electronVersion: EL, out: 'pk/out', overwrite: true, appVersion: V, buildVersion: V, appBundleId: 'app.lumacat.desktop', appCategoryType: 'public.app-category.video', icon: P + '/Lumacat.icns', appCopyright: 'Copyright © 2026 bluestar. All rights reserved.',
  extraResource: fs.readdirSync('pk/res').map(f => 'pk/res/' + f),
  extendInfo: { NSMicrophoneUsageDescription: 'Lumacat writes down what you say in the chat. / 채팅에 말로 쓸 때 마이크를 써.', NSDocumentsFolderUsageDescription: 'Lumacat keeps your projects in Documents → Lumacat. / 프로젝트를 문서 폴더의 Lumacat에 저장해.', NSDesktopFolderUsageDescription: 'Lumacat opens files on the desktop and can put a project icon there. / 바탕화면 파일을 열고 프로젝트 아이콘을 만들 때 써.', NSDownloadsFolderUsageDescription: 'Lumacat opens files you pick in Downloads. / 다운로드 폴더에서 고른 파일을 열 때 써.', NSRemovableVolumesUsageDescription: 'Lumacat opens files on your drives. / 외장 디스크의 파일을 열 때 써.', NSNetworkVolumesUsageDescription: 'Lumacat opens files on network drives. / 네트워크 드라이브의 파일을 열 때 써.', LSMinimumSystemVersion: '12.0', NSHighResolutionCapable: true,
    CFBundleDocumentTypes: [{ CFBundleTypeName: 'Lumacat Script', CFBundleTypeExtensions: ['cmpo'], CFBundleTypeIconFile: 'cmpo.icns', CFBundleTypeRole: 'Editor', LSHandlerRank: 'Owner' }] } });
console.log(r[0]);
J
node pk.mjs $A $P $V $EL; rm -rf out/Lumacat.app; mv pk/out/Lumacat-darwin-$A/Lumacat.app out/; cp pk/out/Lumacat-darwin-$A/LICENSE* out/Lumacat.app/Contents/Resources/licenses/ 2>/dev/null || true
R=out/Lumacat.app/Contents/Resources; chmod 755 $R/ffmpeg/* $R/whisper/*
# ad-hoc signature (no Apple account): Apple chips start nothing without one
find $R -type f \( -name '*.node' -o -name '*.dylib' -o -path '*/ffmpeg/*' -o -path '*/whisper/*' \) -print0 | xargs -0 -n1 codesign --force --sign -
codesign --force --deep --sign - out/Lumacat.app; codesign --verify --deep --strict out/Lumacat.app && echo SIGNED; du -sh out/Lumacat.app
for f in $(find $R -name '*.dylib' -type f) out/Lumacat.app/Contents/MacOS/Lumacat; do echo "$f $(vtool -show-build "$f" | grep minos)"; done
