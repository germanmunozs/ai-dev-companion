#!/bin/sh
# Builds NEO.app in Release and packages it as a .zip and a .dmg (ANP-35). Developer tool; NEO itself
# never runs it.
#
# The app is the universal (Apple Silicon and Intel) Release build, signed ad hoc as the project is set
# up: there is no Developer ID yet (ANP-29), so macOS asks the user to confirm the first launch (see the
# README). The version comes from the project's MARKETING_VERSION.
#
# Usage:
#   scripts/package-macos.sh OUT
# OUT must not exist yet. It receives NEO-<version>-macos.zip, NEO-<version>-macos.dmg and SHA256SUMS.

set -eu

usage() {
	echo "usage: scripts/package-macos.sh OUT" >&2
	exit 2
}

die() {
	echo "package-macos: $*" >&2
	exit 1
}

[ $# -eq 1 ] || usage
out="$1"
[ ! -e "$out" ] || die "$out already exists"

root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "package-macos: building NEO (Release)" >&2
xcodebuild -project "$root/macos/NEO.xcodeproj" -scheme NEO -configuration Release \
	-destination 'generic/platform=macOS' -derivedDataPath "$work/derived" build >"$work/build.log" 2>&1 ||
	{
		tail -20 "$work/build.log" >&2
		die "the Release build failed"
	}
app="$work/derived/Build/Products/Release/NEO.app"
[ -d "$app" ] || die "NEO.app was not built"

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
case "$version" in '' | *[!0-9.]*) die "unexpected version: $version" ;; esac
archs="$(lipo -archs "$app/Contents/MacOS/NEO")"
case "$archs" in *arm64*x86_64* | *x86_64*arm64*) ;; *) die "NEO is not universal: $archs" ;; esac
codesign --verify --deep --strict "$app" || die "the signature of NEO.app does not verify"

name="NEO-$version-macos"
mkdir -p "$out"

# The .zip keeps the bundle's signature, permissions and extended attributes.
ditto -c -k --keepParent "$app" "$out/$name.zip"

# The .dmg holds NEO.app and a link to /Applications to drag it onto.
stage="$work/dmg"
mkdir -p "$stage"
ditto "$app" "$stage/NEO.app"
ln -s /Applications "$stage/Applications"
hdiutil create -volname "NEO $version" -srcfolder "$stage" -fs HFS+ -format UDZO -quiet "$out/$name.dmg"

(cd "$out" && shasum -a 256 "$name.zip" "$name.dmg" >SHA256SUMS)
echo "package-macos: NEO $version ($archs)" >&2
cat "$out/SHA256SUMS"
