#!/bin/bash
# Builds SipPhone.xcframework from the stun repo (library/ios) and copies it to
# ios/Frameworks/ (not in git). STUN_DIR defaults to a checkout next to this repo.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
STUN_DIR=${STUN_DIR:-$HERE/../../stun}
"$STUN_DIR/library/ios/build.sh" xcframework
mkdir -p "$HERE/Frameworks"
rm -rf "$HERE/Frameworks/SipPhone.xcframework"
cp -R "$STUN_DIR/library/ios/build/SipPhone.xcframework" "$HERE/Frameworks/"
echo "copied to $HERE/Frameworks/SipPhone.xcframework"
