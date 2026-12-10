# Builds the sip-client program for Android (a static executable, shipped as libsip_client.so).
#
#   podman build --platform linux/amd64 --build-arg ABI=arm64-v8a -t sipclient-android android/native
#   podman create --name sc sipclient-android && podman cp sc:/out/libsip_client.so . && podman rm sc
#
# amd64 because the Android NDK is only published for Linux on x86_64 (emulated on an ARM Mac).
# Each library is its own layer, so a failure redoes only that layer.
FROM --platform=linux/amd64 ubuntu:24.04
ARG ABI=arm64-v8a
ENV ABI=$ABI DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl unzip git cmake ninja-build make pkg-config file xz-utils \
        autoconf automake libtool gettext python3 perl \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL https://dl.google.com/android/repository/android-ndk-r27c-linux.zip -o /tmp/ndk.zip \
    && unzip -q /tmp/ndk.zip -d /opt && mv /opt/android-ndk-r27c /opt/ndk && rm /tmp/ndk.zip

COPY env.sh /opt/env.sh
COPY bin/pkg-config /opt/bin/pkg-config
WORKDIR /src

# OpenSSL
RUN . /opt/env.sh && curl -fsSL https://github.com/openssl/openssl/releases/download/openssl-3.0.16/openssl-3.0.16.tar.gz | tar xz \
    && cd openssl-3.0.16 \
    && ./Configure $SSLARCH -D__ANDROID_API__=$API no-shared no-tests --prefix=$PREFIX --libdir=lib \
    && make -j"$(nproc)" build_libs && make install_dev

# libevent (with its OpenSSL part)
RUN . /opt/env.sh && curl -fsSL https://github.com/libevent/libevent/releases/download/release-2.1.12-stable/libevent-2.1.12-stable.tar.gz | tar xz \
    && cd libevent-2.1.12-stable \
    && ./configure --host=$HOST --prefix=$PREFIX --disable-shared --enable-static \
        --disable-samples --disable-libevent-regress --disable-debug-mode \
    && make -j"$(nproc)" && make install

# Lua 5.4 (no pkg-config file of its own: made here under the name stun looks for)
RUN . /opt/env.sh && curl -fsSL https://www.lua.org/ftp/lua-5.4.7.tar.gz | tar xz \
    && cd lua-5.4.7 \
    && make -C src -j"$(nproc)" CC="$CC" AR="$AR rcu" RANLIB="$RANLIB" SYSCFLAGS="-DLUA_USE_POSIX" liblua.a \
    && install -d $PREFIX/include $PREFIX/lib/pkgconfig \
    && cp src/lua.h src/luaconf.h src/lualib.h src/lauxlib.h src/lua.hpp $PREFIX/include/ \
    && cp src/liblua.a $PREFIX/lib/liblua5.4.a \
    && printf 'prefix=%s\nName: lua5.4\nDescription: Lua\nVersion: 5.4.7\nLibs: -L${prefix}/lib -llua5.4 -lm\nCflags: -I${prefix}/include\n' $PREFIX > $PREFIX/lib/pkgconfig/lua5.4.pc

# mbedTLS 2.28 (bctoolbox 5.2 does not build with 3.x): bctoolbox's crypto
RUN . /opt/env.sh && curl -fsSL https://github.com/Mbed-TLS/mbedtls/archive/refs/tags/v2.28.9.tar.gz | tar xz \
    && cd mbedtls-2.28.9 \
    && cmake -S . -B build $CMAKE_ANDROID -DENABLE_TESTING=OFF -DENABLE_PROGRAMS=OFF -DMBEDTLS_FATAL_WARNINGS=OFF \
    && cmake --build build && cmake --install build

# bctoolbox (oRTP's base library); the version is close to the 5.2 that Ubuntu ships
RUN . /opt/env.sh && git clone --depth 1 --branch 5.2.114 https://github.com/BelledonneCommunications/bctoolbox.git \
    && cd bctoolbox \
    && cmake -S . -B build $CMAKE_ANDROID -DENABLE_TESTS_COMPONENT=OFF -DENABLE_UNIT_TESTS=OFF \
        -DENABLE_STRICT=OFF -DENABLE_DECAF=OFF -DENABLE_SHARED=OFF -DENABLE_STATIC=ON \
        -DCMAKE_C_FLAGS="-I$PREFIX/include" -DCMAKE_CXX_FLAGS="-I$PREFIX/include" \
    && cmake --build build && cmake --install build

# oRTP (RTP/RTCP)
RUN . /opt/env.sh && git clone --depth 1 --branch 5.2.114 https://github.com/BelledonneCommunications/ortp.git \
    && cd ortp \
    && cmake -S . -B build $CMAKE_ANDROID -DENABLE_DOC=OFF -DENABLE_UNIT_TESTS=OFF -DENABLE_STRICT=OFF -DENABLE_SHARED=OFF -DENABLE_STATIC=ON \
        -DCMAKE_C_FLAGS="-I$PREFIX/include" -DCMAKE_CXX_FLAGS="-I$PREFIX/include" \
    && cmake --build build && cmake --install build

# Sofia-SIP (signalling); no glib. Built with OpenSSL because its websocket code needs the TLS part.
# Its struct clone_args has the name of a Linux kernel struct that Android's headers define: renamed; __bswap_64 is glibc only.
RUN . /opt/env.sh && git clone --depth 1 --branch v1.13.17 https://github.com/freeswitch/sofia-sip.git \
    && cd sofia-sip \
    && grep -rl '\bclone_args\b' libsofia-sip-ua | xargs sed -i 's/\bclone_args\b/su_clone_args/g' \
    && ./bootstrap.sh \
    && ./configure --host=$HOST --prefix=$PREFIX --disable-shared --enable-static \
        --with-openssl --without-glib --without-doxygen \
        CFLAGS="-O2 -D__bswap_64=__builtin_bswap64" LIBS="-lssl -lcrypto -ldl" \
    && make -j"$(nproc)" && make install \
    && sed -i 's|^Libs:.*|& -lssl -lcrypto -ldl|' $PREFIX/lib/pkgconfig/sofia-sip-ua.pc

RUN . /opt/env.sh && pkg-config --exists libevent libevent_openssl libssl libcrypto lua5.4 ortp bctoolbox sofia-sip-ua && echo "deps so far: ok"

# Sofia-SIP's content-encoding code uses zlib, which the Android system provides.
RUN . /opt/env.sh && sed -i 's|^Libs:.*|& -lz|' $PREFIX/lib/pkgconfig/sofia-sip-ua.pc

# The sip-client itself, from the stun repository at a fixed commit (change STUN_REF to move on).
ARG STUN_REPO=https://github.com/naushada/stun.git
ARG STUN_REF=ff95dc1b9060a92754b673aee6659c425ffbe0bb
RUN git init -q stun && cd stun \
    && git remote add origin $STUN_REPO \
    && git fetch -q --depth 1 origin $STUN_REF \
    && git checkout -q FETCH_HEAD

RUN . /opt/env.sh && cd stun \
    && cmake -S . -B build $CMAKE_ANDROID \
        -DCMAKE_CXX_STANDARD_LIBRARIES="$PREFIX/lib/libmbedtls.a $PREFIX/lib/libmbedx509.a $PREFIX/lib/libmbedcrypto.a -llog" \
    && cmake --build build --target sip-client

# Android unpacks only files named lib*.so from an app, so the program is shipped under that name.
RUN . /opt/env.sh && mkdir -p /out && cp stun/build/sip-client /out/libsip_client.so \
    && $STRIP /out/libsip_client.so && file /out/libsip_client.so \
    && ! llvm-readelf -d /out/libsip_client.so | grep -E 'NEEDED.*(ortp|bctoolbox|ssl|crypto|event|sofia|mbed|lua)' && ls -l /out
