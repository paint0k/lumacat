#!/bin/bash
# ffbuild.sh <out> [arm64|x86_64]   ffmpeg + ffprobe (LGPL) and whisper.cpp for a Mac, static, macOS 12 and later. The other chip is cross-built.
set -euo pipefail
OUT=$1; HOST=$(uname -m); A=${2:-$HOST}; mkdir -p $OUT; OUT=$(cd $OUT; pwd); export MACOSX_DEPLOYMENT_TARGET=12.0; J=$(sysctl -n hw.ncpu); P=$PWD/pre-$A; mkdir -p $P work-$A; cd work-$A
export PKG_CONFIG_PATH=$P/lib/pkgconfig PKG_CONFIG_LIBDIR=$P/lib/pkgconfig
CM="-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DCMAKE_OSX_ARCHITECTURES=$A"; MES=; VPX=; FF=; METAL=ON; [ $A = x86_64 ] && METAL=OFF # whisper's Metal needs an Apple chip
if [ $A != $HOST ]; then T="-target $A-apple-macos12"; CM="$CM -DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_SYSTEM_PROCESSOR=$A"; VPX="--target=arm64-darwin20-gcc"
  FAM=aarch64; [ $A = x86_64 ] && { FAM=x86_64; VPX="--target=x86_64-darwin20-gcc"; }
  printf "[binaries]\nc = ['clang','-arch','$A']\ncpp = ['clang++','-arch','$A']\nar = 'ar'\nstrip = 'strip'\npkg-config = 'pkg-config'\n[host_machine]\nsystem = 'darwin'\ncpu_family = '$FAM'\ncpu = '$FAM'\nendian = 'little'\n" > cross.txt; MES="--cross-file=$PWD/cross.txt"
  FF="--enable-cross-compile --target-os=darwin --arch=$A --cc=clang --cxx=clang++ --pkg-config=pkg-config"; XC="-arch $A"; else XC=; fi
run() { local n=$1; shift; echo "== $n $(date +%T)"; "$@" > $n.log 2>&1 || { tail -40 $n.log; exit 1; }; }
git clone -q --depth 1 -b 1.5.5 https://github.com/videolan/dav1d; git clone -q --depth 1 -b v1.17.0 https://github.com/webmproject/libvpx; git clone -q --depth 1 -b v4.3.0 https://gitlab.com/AOMediaCodec/SVT-AV1.git; git clone -q --depth 1 -b n9.1 https://github.com/FFmpeg/FFmpeg; git clone -q --depth 1 -b v1.9.6 https://github.com/ggml-org/whisper.cpp
dav() { cd dav1d; meson setup b $MES --prefix=$P --libdir=lib --default-library=static --buildtype=release -Denable_tools=false -Denable_tests=false; ninja -C b install; }
vpx() { cd libvpx; CC="clang $XC" CXX="clang++ $XC" LD="clang++ $XC" AS=$([ $A = arm64 ] && echo "clang $XC -c" || echo nasm) ./configure $VPX --prefix=$P --disable-shared --enable-static --disable-examples --disable-tools --disable-docs --disable-unit-tests --enable-vp9-highbitdepth --enable-pic; make -j$J; make install; }
svt() { cd SVT-AV1; cmake -S . -B b -G Ninja $CM -DBUILD_APPS=OFF -DCMAKE_INSTALL_PREFIX=$P -DCMAKE_INSTALL_LIBDIR=lib; ninja -C b install; }
ffm() { cd FFmpeg; ./configure $FF --prefix=$P --pkg-config-flags=--static --disable-shared --enable-static --disable-autodetect --enable-videotoolbox --enable-audiotoolbox --enable-zlib --enable-bzlib --enable-iconv --enable-pthreads --enable-libdav1d --enable-libvpx --enable-libsvtav1 --disable-doc --disable-ffplay --disable-debug --extra-cflags="$XC -I$P/include" --extra-cxxflags="$XC" --extra-ldflags="$XC -L$P/lib" --extra-libs="-lc++ -liconv" || { tail -40 ffbuild/config.log; return 1; }; make -j$J ffmpeg ffprobe; }
whi() { cd whisper.cpp; cmake -S . -B b $CM -DGGML_METAL=$METAL -DGGML_NATIVE=OFF -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_OPENMP=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_SDL2=OFF; cmake --build b -j$J --config Release --target whisper-cli whisper-server; }
for n in whi dav vpx svt ffm; do run $n bash -euo pipefail -c "$(declare -f $n); P='$P' J=$J A=$A XC='$XC' MES='$MES' VPX='$VPX' FF='$FF' CM='$CM' METAL=$METAL; $n"; done
mkdir -p $OUT/ffmpeg $OUT/whisper $OUT/test; cp FFmpeg/ffmpeg FFmpeg/ffprobe $OUT/ffmpeg/; cp FFmpeg/COPYING.LGPLv2.1 $OUT/FFmpeg-LICENSE.txt; cp whisper.cpp/b/bin/whisper-cli whisper.cpp/b/bin/whisper-server $OUT/whisper/; strip $OUT/ffmpeg/* $OUT/whisper/*; cp whisper.cpp/models/for-tests-ggml-base.bin whisper.cpp/samples/jfk.wav $OUT/test/
for f in $OUT/ffmpeg/* $OUT/whisper/*; do lipo -archs "$f" | grep -qx $A || { echo "wrong chip $f"; exit 1; }; otool -L "$f" | tail -n +2 | grep -v "/usr/lib/\|/System/" && { echo "needs a library that is not on every Mac: $f"; exit 1; }; vtool -show-build "$f" | grep minos; done; echo built $A
