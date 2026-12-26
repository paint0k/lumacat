#!/bin/bash
# ffmpeg + ffprobe (LGPL) and whisper.cpp for this Mac, static, macOS 12 and later  → $1
set -euo pipefail
OUT=$1; mkdir -p $OUT; OUT=$(cd $OUT; pwd); export MACOSX_DEPLOYMENT_TARGET=12.0; J=$(sysctl -n hw.ncpu); P=$PWD/pre; mkdir -p $P work; cd work
export PKG_CONFIG_PATH=$P/lib/pkgconfig PKG_CONFIG_LIBDIR=$P/lib/pkgconfig
git clone -q --depth 1 -b 1.5.5 https://github.com/videolan/dav1d; (cd dav1d && meson setup b --prefix=$P --libdir=lib --default-library=static --buildtype=release -Denable_tools=false -Denable_tests=false >/dev/null && ninja -C b install >/dev/null)
git clone -q --depth 1 -b v1.17.0 https://github.com/webmproject/libvpx; (cd libvpx && ./configure --prefix=$P --disable-shared --enable-static --disable-examples --disable-tools --disable-docs --disable-unit-tests --enable-vp9-highbitdepth --enable-pic >/dev/null && make -j$J >/dev/null 2>&1 && make install >/dev/null)
git clone -q --depth 1 -b v4.3.0 https://gitlab.com/AOMediaCodec/SVT-AV1.git; (cd SVT-AV1 && M=ON; [ $(uname -m) = x86_64 ] && M=OFF # Metal needs an Apple chip
cmake -S . -B b -DGGML_METAL=$M -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DBUILD_APPS=OFF -DCMAKE_INSTALL_PREFIX=$P -DCMAKE_INSTALL_LIBDIR=lib >/dev/null && ninja -C b install >/dev/null)
git clone -q --depth 1 -b n9.1 https://github.com/FFmpeg/FFmpeg; cd FFmpeg
./configure --prefix=$P --pkg-config-flags=--static --disable-shared --enable-static --disable-autodetect --enable-videotoolbox --enable-audiotoolbox --enable-zlib --enable-bzlib --enable-iconv --enable-pthreads --enable-libdav1d --enable-libvpx --enable-libsvtav1 --disable-doc --disable-ffplay --disable-debug --extra-cflags="-I$P/include" --extra-ldflags="-L$P/lib" --extra-libs="-lc++" || { tail -40 ffbuild/config.log; exit 1; }
make -j$J ffmpeg ffprobe > make.log 2>&1 || { tail -40 make.log; exit 1; }; strip ffmpeg ffprobe; mkdir -p $OUT/ffmpeg; cp ffmpeg ffprobe $OUT/ffmpeg/; cp COPYING.LGPLv2.1 $OUT/FFmpeg-LICENSE.txt; cd ..
git clone -q --depth 1 -b v1.9.6 https://github.com/ggml-org/whisper.cpp; cd whisper.cpp
cmake -S . -B b -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_OPENMP=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_SDL2=OFF >/dev/null; cmake --build b -j$J --config Release --target whisper-cli whisper-server > make.log 2>&1 || { tail -40 make.log; exit 1; }
mkdir -p $OUT/whisper $OUT/test; cp b/bin/whisper-cli b/bin/whisper-server $OUT/whisper/; strip $OUT/whisper/*; cp models/for-tests-ggml-base.bin samples/jfk.wav $OUT/test/
for f in $OUT/ffmpeg/* $OUT/whisper/*; do echo "$f"; otool -L "$f" | tail -n +2 | grep -v "/usr/lib/\|/System/" && { echo "needs a library that is not on every Mac"; exit 1; }; vtool -show-build "$f" | grep minos; done; true
