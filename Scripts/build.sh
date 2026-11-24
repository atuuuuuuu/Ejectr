#!/bin/bash
# Build Ejectr.app (Apple silicon + Intel).
#
#   Scripts/build.sh            build, sign with your Apple Development certificate, install to /Applications, launch
#   Scripts/build.sh release    build, sign ad-hoc and zip it to build/Ejectr-macOS.zip for a GitHub release
#
# A stable signature keeps the Launch at Login entry valid across rebuilds.
# The release zip is signed ad-hoc so it carries no personal certificate details.
set -euo pipefail
cd "$(dirname "$0")/.."
MODE=${1:-install}
ARGS=(-c release --arch arm64 --arch x86_64)
swift build "${ARGS[@]}"

APP=build/Ejectr.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build "${ARGS[@]}" --show-bin-path)/Ejectr" "$APP/Contents/MacOS/"
cp Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

if [[ $MODE == release ]]; then
  codesign --force --options runtime --sign - "$APP"
  (cd build && rm -f Ejectr-macOS.zip && ditto -c -k --keepParent Ejectr.app Ejectr-macOS.zip)
  shasum -a 256 build/Ejectr-macOS.zip
  exit 0
fi

# Pick a signing identity by hash: Xcode can leave a revoked certificate with the same name next to the new one.
IDENTITY=${SIGN_IDENTITY:-$(security find-identity -p codesigning | grep -E "Apple Development|Developer ID" \
  | grep -vE "REVOKED|EXPIRED" | awk '{print $2; exit}')}
codesign --force --options runtime --sign "${IDENTITY:--}" "$APP"
if [[ "$(spctl -a -t exec "$APP" 2>&1 || true)" == *CERT_REVOKED* ]]; then
  echo "Certificate $IDENTITY is revoked. Make a new one in Xcode > Settings > Accounts > Manage Certificates."
  exit 1
fi

pkill -x Ejectr 2>/dev/null || true
rm -rf /Applications/Ejectr.app && ditto "$APP" /Applications/Ejectr.app
open /Applications/Ejectr.app
echo "Installed /Applications/Ejectr.app (signed with ${IDENTITY:-ad-hoc})"
