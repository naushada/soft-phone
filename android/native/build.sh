#!/bin/sh
# Builds the sip-client for Android in Podman and puts it where the app packages it:
#   android/app/src/main/jniLibs/<abi>/libsip_client.so
# Usage: native/build.sh [arm64-v8a|armeabi-v7a|x86_64]     (STUN_REF=<commit> to build another version)
set -eu
ABI=${1:-arm64-v8a}
cd "$(dirname "$0")"
podman build --platform linux/amd64 --build-arg ABI="$ABI" \
    ${STUN_REF:+--build-arg STUN_REF="$STUN_REF"} -t "sipclient-android-$ABI" .
id=$(podman create "sipclient-android-$ABI")
trap 'podman rm "$id" >/dev/null' EXIT
mkdir -p "../app/src/main/jniLibs/$ABI"
podman cp "$id:/out/libsip_client.so" "../app/src/main/jniLibs/$ABI/libsip_client.so"
ls -l "../app/src/main/jniLibs/$ABI/libsip_client.so"
