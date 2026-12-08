#!/bin/sh
# Xcode 16.3/16.4 + iOS 18.4/18.5 시뮬레이터에서 앱이 켜지자마자
#   "Library not loaded: /usr/lib/swift/libswiftWebKit.dylib"
# 로 죽는 Apple 쪽 버그 우회 (developer.apple.com/forums/thread/785964).
# 18.x 런타임은 이 라이브러리를 /usr/lib/swift 가 아니라 Cryptexes 안에 두는데 dyld 가 거기를 안 본다.
#
# 시뮬레이터 빌드에서만 동작하고 실기기 빌드는 건드리지 않는다.
#  1) 런타임의 Cryptexes 에 있는 libswiftWebKit.dylib 를 앱 Frameworks 에 복사
#  2) 그 라이브러리를 절대 경로로 참조하는 바이너리(Runner, Runner.debug.dylib)의 로드 경로를
#     @rpath 로 바꾼다 → /usr/lib/swift(17.x 런타임) 다음 @executable_path/Frameworks(18.x) 순으로 찾는다.
set -e
[ "$PLATFORM_NAME" = "iphonesimulator" ] || exit 0

APP="$TARGET_BUILD_DIR/$WRAPPER_NAME"
LIB=libswiftWebKit.dylib
ABS="/usr/lib/swift/$LIB"
BINS="$APP/$EXECUTABLE_NAME $APP/$EXECUTABLE_NAME.debug.dylib"

needs=0
for bin in $BINS; do
  [ -f "$bin" ] && otool -L "$bin" | grep -q "$ABS" && needs=1
done
[ "$needs" = 1 ] || exit 0

SRC=$(ls -d /Library/Developer/CoreSimulator/Volumes/*/Library/Developer/CoreSimulator/Profiles/Runtimes/*.simruntime/Contents/Resources/RuntimeRoot/System/Cryptexes/OS/usr/lib/swift/$LIB 2>/dev/null | sort -V | tail -1)
if [ -z "$SRC" ]; then
  echo "warning: [fix_simulator_swiftwebkit] $LIB 을 시뮬레이터 런타임에서 못 찾아 건너뜀"
  exit 0
fi

mkdir -p "$APP/Frameworks"
cp -f "$SRC" "$APP/Frameworks/$LIB"
codesign -f -s - "$APP/Frameworks/$LIB"
for bin in $BINS; do
  if [ -f "$bin" ] && otool -L "$bin" | grep -q "$ABS"; then
    install_name_tool -change "$ABS" "@rpath/$LIB" "$bin"
    codesign -f -s - "$bin"
  fi
done
echo "note: [fix_simulator_swiftwebkit] $LIB 을 앱에 넣고 @rpath 로 바꿈 ($(basename "$(echo "$SRC" | sed 's#/Contents/Resources.*##')"))"
