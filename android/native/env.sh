# Sourced by every build step: points the compilers and pkg-config at the Android toolchain.
export NDK=/opt/ndk
export API=26
export TOOLBIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
case "$ABI" in
  arm64-v8a)   export TRIPLE=aarch64-linux-android;      export HOST=aarch64-linux-android;   export SSLARCH=android-arm64 ;;
  armeabi-v7a) export TRIPLE=armv7a-linux-androideabi;   export HOST=arm-linux-androideabi;   export SSLARCH=android-arm ;;
  x86_64)      export TRIPLE=x86_64-linux-android;       export HOST=x86_64-linux-android;    export SSLARCH=android-x86_64 ;;
  *) echo "unknown ABI $ABI" >&2; return 1 ;;
esac
export CC=$TOOLBIN/${TRIPLE}${API}-clang
export CXX=$TOOLBIN/${TRIPLE}${API}-clang++
export AR=$TOOLBIN/llvm-ar RANLIB=$TOOLBIN/llvm-ranlib STRIP=$TOOLBIN/llvm-strip
export ANDROID_NDK_ROOT=$NDK ANDROID_NDK_HOME=$NDK
export PREFIX=/opt/deps
# for ./configure builds
export CPPFLAGS="-I$PREFIX/include" LDFLAGS="-L$PREFIX/lib"
# only the libraries built here, never the container's own
export PKG_CONFIG_LIBDIR=$PREFIX/lib/pkgconfig PKG_CONFIG_PATH=
export PATH=/opt/bin:$TOOLBIN:$PATH
# CMake arguments for every dependency built with CMake
export CMAKE_ANDROID="-G Ninja -DCMAKE_TOOLCHAIN_FILE=$NDK/build/cmake/android.toolchain.cmake -DANDROID_ABI=$ABI -DANDROID_PLATFORM=android-$API -DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_PREFIX_PATH=$PREFIX -DCMAKE_FIND_ROOT_PATH=$PREFIX -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF"
