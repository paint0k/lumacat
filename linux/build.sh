#!/bin/bash
# build.sh <arm64|x64> <payload> <conda env> <models folder> <out>   the whole Mac app on Linux (no Mac needed): Lumacat.app + Lumacat-mac-<arch>.zip
set -euo pipefail
A=$1; P=$(realpath $2); E=$(realpath $3); M=$(realpath "$4"); mkdir -p $5; O=$(realpath $5); K=$(cd $(dirname $0); pwd); V=$(cat $P/VERSION); RC=${RCODESIGN:-/home/user/dl/rc/bin/rcodesign}
W=$O/w-$A; rm -rf $W; mkdir -p $W/pk/res $W/ort; cd $W; [ -d $O/node_modules ] || (cd $O; npm init -y >/dev/null; npm i --silent --no-audit --no-fund @electron/packager@18 >/dev/null); ln -s $O/node_modules node_modules
cp -r $P/licenses $P/mcp pk/res/; cp $P/cmpo.icns pk/res/; cp -r "$M" pk/res/models; python3 $K/tools.py $E pk/res; cp $P/imgdec-$A.node pk/res/ffmpeg/imgdec.node
OV=1.31.1; [ $A = x64 ] && OV=1.23.2; mkdir pk/res/ortn; for m in node common; do mkdir -p pk/res/ortn/ort-$m; npm pack --silent onnxruntime-$m@$OV --pack-destination ort >/dev/null; tar xzf ort/onnxruntime-$m-$OV.tgz -C pk/res/ortn/ort-$m --strip-components 1; done
( cd pk/res/ortn/ort-node; for d in bin/napi-v*/*; do [ $(basename $d) = darwin ] || rm -rf $d; done; for d in bin/napi-v*/darwin/*; do [ $(basename $d) = $A ] || rm -rf $d; done; rm -rf script lib; grep -rl 'require("onnxruntime-common")' dist | xargs sed -i 's#require("onnxruntime-common")#require("../../ort-common")#'
  cd bin/napi-v*/darwin/$A; if [ -f libonnxruntime.1.dylib ] && [ ! -L libonnxruntime.1.dylib ] && [ -f libonnxruntime.$OV.dylib ]; then rm libonnxruntime.1.dylib; ln -s libonnxruntime.$OV.dylib libonnxruntime.1.dylib; fi; ls -la )
sed -n "/^cat > pk.mjs/,/^J\$/p" $K/../runner/assemble.sh | sed '1d;$d' > pk.mjs; node pk.mjs $A $P $V 33.4.11 | tail -1
rm -rf $O/$A; mkdir $O/$A; mv pk/out/Lumacat-darwin-$A/Lumacat.app $O/$A/; cp pk/out/Lumacat-darwin-$A/LICENSE* $O/$A/Lumacat.app/Contents/Resources/licenses/; cd $O/$A; R=Lumacat.app/Contents/Resources; chmod 755 $R/ffmpeg/* $R/whisper/*
find $R -type f \( -name '*.node' -o -name '*.dylib' -o -path '*/Resources/ffmpeg/*' -o -path '*/Resources/whisper/*' \) | while read f; do $RC sign "$f" >/dev/null 2>$W/sign.log || { cat $W/sign.log; exit 1; }; done
$RC sign Lumacat.app > $W/sign.log 2>&1 || { tail -20 $W/sign.log; exit 1; }
rm -f $O/Lumacat-mac-$A.zip; zip -qry -6 $O/Lumacat-mac-$A.zip Lumacat.app; ls -la $O/*.zip; du -sh Lumacat.app; rm -rf $W
