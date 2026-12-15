#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp="$(mktemp -d -t MenuHive-build)"
trap 'rm -rf "$tmp"' EXIT
app="蜂窝提醒.app"
mode="${1:-local}"
case "$mode" in
    test)
        xcrun swiftc -D HIVE_TEST Sources/*.swift Tests/*.swift -o "$tmp/tests"
        "$tmp/tests" "${2:-}"
        exit ;;
    release|local) ;;
    *) echo "Usage: ./build.sh [test [snapshot-directory] | release]" >&2; exit 2 ;;
esac

contents="$tmp/$app/Contents"
mkdir -p "$tmp/Hive.iconset" "$contents/MacOS" "$contents/Resources"
cp Support/Info.plist "$contents/Info.plist"
cp LICENSE "$contents/Resources/"
xcrun swift Support/make-icon.swift "$tmp/Hive.iconset"
iconutil -c icns -o "$contents/Resources/Hive.icns" "$tmp/Hive.iconset"
minimum="$(plutil -extract LSMinimumSystemVersion raw Support/Info.plist)"
compile_arch() {
    xcrun swiftc -O -module-name MenuHive -file-prefix-map "$PWD=." \
        -target "$1-apple-macosx$minimum" Sources/*.swift -o "$2"
}
if [ "$mode" = release ]; then
    compile_arch arm64 "$tmp/arm64"
    compile_arch x86_64 "$tmp/x86_64"
    xcrun lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$contents/MacOS/MenuHive"
    xcrun lipo "$contents/MacOS/MenuHive" -verify_arch arm64 x86_64
else
    compile_arch "$(uname -m)" "$contents/MacOS/MenuHive"
fi
codesign --force --sign - --timestamp=none "$tmp/$app"
codesign --verify --strict --all-architectures "$tmp/$app"

if [ "$mode" = release ]; then
    version="$(plutil -extract CFBundleShortVersionString raw Support/Info.plist)"
    name="MenuHive-$version-macOS-universal"
    mkdir -p "$tmp/disk" dist
    ditto --norsrc --noextattr --noqtn "$tmp/$app" "$tmp/disk/$app"
    ditto -c -k --norsrc --noextattr --noqtn --keepParent "$tmp/disk/$app" "dist/$name.zip"
    ln -s /Applications "$tmp/disk/Applications"
    cp "$contents/Resources/Hive.icns" "$tmp/disk/.VolumeIcon.icns"
    xcrun SetFile -a C "$tmp/disk"
    # Optional Finder layout. Building the app itself only needs Apple's tools.
    if python3 -c 'import ds_store' 2>/dev/null; then
        python3 Support/dmg-layout.py "$tmp/disk" "$app"
    fi
    hdiutil create -quiet -ov -format UDZO -fs HFS+ -volname MenuHive \
        -srcfolder "$tmp/disk" "dist/$name.dmg"
    (cd dist && shasum -a 256 "$name.dmg" "$name.zip" > SHA256SUMS.txt)
    echo "$PWD/dist"
    exit
fi

if test -e "$app"; then
    test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")" = local.recordtool.MenuHive
fi
ditto "$tmp/$app" "$app"
codesign --verify --strict "$app"
echo "$PWD/$app"
