#!/bin/bash
# Runs NEO's automated quality gates G1-G8 (specs/001-notch-prototype/plan.md,
# specs/002-watch-manual-path/plan.md and specs/003-mvvm-architecture/plan.md, *Quality Gates*) and
# fails on the first one that does not pass. G8 runs before G7, so the cheap checks come first. Used by
# .github/workflows/ci.yml and runnable locally from the repository root: scripts/ci-gates.sh
#
# Build products and result bundles go to a temporary directory ($RUNNER_TEMP on GitHub Actions).

set -euo pipefail

cd "$(dirname "$0")/.."
work="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/neo-gates.XXXXXX")"
trap 'rm -rf "$work"' EXIT

project=macos/NEO.xcodeproj
destination='platform=macOS'

gate() { printf '\n=== %s ===\n' "$*"; }

# Fails when a log has a compiler warning.
no_warnings() {
	if grep -E '(^|: )warning: ' "$1"; then
		echo "FAIL: warnings above" >&2
		exit 1
	fi
}

# Fails unless the result bundle reports 0 warnings and 0 errors.
result_bundle_clean() {
	xcrun xcresulttool get build-results --path "$1" >"$work/results.json"
	python3 -I - "$work/results.json" <<'EOF'
import json, sys
results = json.load(open(sys.argv[1]))
warnings, errors = results.get("warningCount", 0), results.get("errorCount", 0)
print(f"warningCount {warnings}, errorCount {errors}")
for item in results.get("warnings", []):
    print("warning:", item.get("message"))
sys.exit(1 if warnings or errors else 0)
EOF
}

# Fails when grep finds anything (exit 0) or cannot run (exit 2); no match is exit 1.
no_match() {
	set +e
	grep "$@"
	local status=$?
	set -e
	if [ "$status" -ne 1 ]; then
		echo "FAIL: grep $* (exit $status)" >&2
		exit 1
	fi
}

# Fails when a line of NEO's sources outside the file $1 matches the extended pattern $2.
only_in() {
	local found status=0
	found="$(grep -rnE -- "$2" macos/NEO macos/NEOKit/Sources)" || status=$?
	if [ "$status" -gt 1 ]; then
		echo "FAIL: grep $2 (exit $status)" >&2
		exit 1
	fi
	found="$(awk -v file="$1:" 'length && index($0, file) != 1' <<<"$found")"
	if [ -n "$found" ]; then
		printf '%s\nFAIL: only %s may have %s\n' "$found" "$1" "$2" >&2
		exit 1
	fi
}

gate "Toolchain"
xcodebuild -version
swift --version
swift format --version

gate "G1 Format"
swift format lint --strict --recursive macos/

gate "G2 Package build (0 warnings)"
swift build --package-path macos/NEOKit --build-tests 2>&1 | tee "$work/swift-build.log"
no_warnings "$work/swift-build.log"

gate "G3 Package tests"
swift test --package-path macos/NEOKit

gate "G4 App build (0 warnings)"
xcodebuild -project "$project" -scheme NEO -destination "$destination" \
	-derivedDataPath "$work/DerivedData" -resultBundlePath "$work/build.xcresult" \
	clean build
result_bundle_clean "$work/build.xcresult"

gate "G5 No shell, no stray state-changing command, no network; G6 No ai-dev files, no file watching"
no_match -rnE --exclude-dir=.build '/bin/(ba|z)?sh|zsh|osascript|NSAppleScript|"-c"' macos/
no_match -rnE 'workflow-state\.json|\.ai-dev/' macos/NEO macos/NEOKit/Sources
no_match -rnE '"agent"' macos/NEO macos/NEOKit/Sources
# The decisions of a person (spec 008 research H9): one file builds the commands, and one view confirms them.
only_in macos/NEOKit/Sources/NEOCore/GateCommand.swift '"(approve|abandon)"'
only_in macos/NEO/Views/DecisionView.swift '\.confirm\(\)'
# git, only to read user.email, and never the launcher that can offer to install software (H7).
only_in macos/NEOKit/Sources/AIDevClient/GitIdentity.swift '"([^"]*/)?git"'
no_match -rnE 'usr/bin/git' macos/NEO macos/NEOKit/Sources
no_match -rnE 'URLSession|NWConnection|NSURLConnection|CFStream|URLRequest' macos/NEO macos/NEOKit/Sources
no_match -rnE 'FSEvent|DispatchSource\.makeFileSystemObjectSource|kqueue|NSFilePresenter' macos/NEO macos/NEOKit/Sources
# A notification can have a button or a text field only through these (spec 007 research N9).
no_match -rnE 'UNNotificationAction|UNNotificationCategory|UNTextInput|setNotificationCategories|categoryIdentifier' \
	macos/NEO macos/NEOKit/Sources
echo "no matches"

# ADR-007's dependency rule (specs/003-mvvm-architecture/contracts/architecture.md): first prove the
# checker catches each deliberate violation, then check the real tree.
gate "G8 Architecture rules"
scripts/test-architecture-gate.sh
scripts/check-architecture.sh

gate "G7 App tests"
xcodebuild -project "$project" -scheme NEO -destination "$destination" \
	-derivedDataPath "$work/DerivedData" -resultBundlePath "$work/test.xcresult" \
	test
result_bundle_clean "$work/test.xcresult"

gate "All gates passed"
