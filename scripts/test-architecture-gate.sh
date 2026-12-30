#!/bin/bash
# Self-test of gate G8 (specs/003-mvvm-architecture/contracts/architecture.md, *Deliberate
# violations*). It copies the app sources and NEOCore into a temporary directory, adds one deliberate
# violation per case, and checks that scripts/check-architecture.sh reports it with the right rule.
# The working tree is never edited.
#
# Each case is compared with the checker's output on an untouched copy, so the self-test passes
# whether or not the real tree is clean; check-architecture.sh on the real tree checks that.
#
# Usage, from anywhere: scripts/test-architecture-gate.sh

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
checker="$repo/scripts/check-architecture.sh"
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/neo-g8-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT

failures=0

# Makes a fresh copy of the checked sources at $1, laid out like the repository.
make_copy() {
	mkdir -p "$1/macos/NEOKit/Sources"
	cp -R "$repo/macos/NEO" "$1/macos/NEO"
	cp -R "$repo/macos/NEOKit/Sources/NEOCore" "$1/macos/NEOKit/Sources/NEOCore"
}

# Runs the checker on $1; output goes to $2 and the exit code is printed.
run_checker() {
	local status=0
	"$checker" "$1" >"$2" 2>&1 || status=$?
	echo "$status"
}

# The first .swift file, by name, under a directory of the copy.
first_swift() {
	find "$1" -name '*.swift' -type f | LC_ALL=C sort | head -n 1
}

# The checker's lines on a case that are not in the baseline.
new_lines() {
	grep -vxF -f "$work/baseline.out" "$1" || true
}

pass() { printf 'PASS  %s\n' "$1"; }
fail() {
	printf 'FAIL  %s: %s\n' "$1" "$2"
	failures=$((failures + 1))
}

# Baseline: the untouched copy.
make_copy "$work/base"
base_status="$(run_checker "$work/base" "$work/baseline.out")"
if [ "$base_status" != 0 ] && [ "$base_status" != 1 ]; then
	echo "FAIL  baseline: the checker exited $base_status on an untouched copy" >&2
	cat "$work/baseline.out" >&2
	exit 1
fi
echo "Baseline: exit $base_status, $(grep -c 'G8 FAIL:' "$work/baseline.out" || true) violation line(s)"

# One case: $1 name, $2 folder of the copy (relative), $3 text to append ("" = create Stray.swift),
# $4 expected rule id ("none" = no new line).
run_case() {
	local name="$1" folder="$2" text="$3" rule="$4"
	local copy="$work/case-$((++case_number))"
	make_copy "$copy"

	local file
	if [ -z "$text" ]; then
		file="$copy/$folder/Stray.swift"
		printf 'import Foundation\n' >"$file"
	else
		file="$(first_swift "$copy/$folder")"
		if [ -z "$file" ]; then
			fail "$name" "no .swift file in $folder"
			return
		fi
		printf '\n%s\n' "$text" >>"$file"
	fi
	local relative="${file#"$copy"/}"

	local status
	status="$(run_checker "$copy" "$work/case.out")"
	local added
	added="$(new_lines "$work/case.out")"

	if [ "$rule" = none ]; then
		if [ "$status" = 2 ]; then
			fail "$name" "checker exited 2"
		elif [ -n "$added" ]; then
			fail "$name" "unexpected new line(s): $added"
		else
			pass "$name"
		fi
		return
	fi

	if [ "$status" != 1 ]; then
		fail "$name" "expected exit 1, got $status"
	elif ! grep -qF "G8 FAIL: $relative:" <<<"$added"; then
		fail "$name" "no new line for $relative; new lines: ${added:-none}"
	elif ! grep -F "G8 FAIL: $relative:" <<<"$added" | grep -qF ": $rule "; then
		fail "$name" "new line for $relative lacks rule $rule: $added"
	else
		pass "$name"
	fi
}

case_number=0
run_case "A0 file outside the layer folders" macos/NEO "" A0
run_case "A1 import AppKit in Model" macos/NEO/Model "import AppKit" A1
run_case "A2 @preconcurrency import SwiftUI in ViewModels" macos/NEO/ViewModels \
	"@preconcurrency import SwiftUI" A2
run_case "A2 import struct AppKit.NSColor in ViewModels" macos/NEO/ViewModels \
	"import struct AppKit.NSColor" A2
run_case "A3 import AIDevClient in Views" macos/NEO/Views "import AIDevClient" A3
run_case "A4 StatusRefresher named in Views" macos/NEO/Views "let _: StatusRefresher? = nil" A4
run_case "A4 ShortcutSettings named in Views" macos/NEO/Views "let _: ShortcutSettings? = nil" A4
run_case "A4 NotificationSettings named in Views" macos/NEO/Views \
	"let _: NotificationSettings? = nil" A4
run_case "A4 ApproverSettings named in Views" macos/NEO/Views \
	"let _: ApproverSettings? = nil" A4
run_case "A4 ApproverPreferences named in Views" macos/NEO/Views \
	"let _: (any ApproverPreferences)? = nil" A4
run_case "A4 ApproverSource named in Views" macos/NEO/Views \
	"let _: ApproverSource? = nil" A4
run_case "A4 DecisionService named in Views" macos/NEO/Views \
	"let _: DecisionService? = nil" A4
run_case "A4 GuideReader named in Views" macos/NEO/Views "let _: GuideReader? = nil" A4
run_case "A6 import Carbon in Views" macos/NEO/Views "import Carbon" A6
run_case "A6 import Carbon.HIToolbox in App" macos/NEO/App "import Carbon.HIToolbox" A6
run_case "A7 import UserNotifications in Views" macos/NEO/Views "import UserNotifications" A7
run_case "A7 @preconcurrency import UserNotifications in App" macos/NEO/App \
	"@preconcurrency import UserNotifications" A7
run_case "A5 import os in NEOCore" macos/NEOKit/Sources/NEOCore "import os" A5
run_case "commented import in ViewModels" macos/NEO/ViewModels "// import AppKit" none

# Usage: a root with no macos/NEO is exit 2.
mkdir -p "$work/empty"
empty_status="$(run_checker "$work/empty" "$work/empty.out")"
if [ "$empty_status" = 2 ]; then
	pass "a root with no macos/NEO exits 2"
else
	fail "a root with no macos/NEO exits 2" "got $empty_status"
fi

if [ "$failures" -ne 0 ]; then
	echo "G8 self-test: $failures case(s) failed"
	exit 1
fi
echo "G8 self-test: OK"
