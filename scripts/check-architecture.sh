#!/bin/bash
# Gate G8: the MVVM dependency rule of ADR-007 (docs/architecture/adr-007-mvvm-app-architecture.md),
# as specs/003-mvvm-architecture/contracts/architecture.md defines it.
#
#   A0  every .swift file under macos/NEO/ is in App/, Model/, ViewModels/ or Views/
#   A1  Model/ imports no AppKit, SwiftUI or Cocoa
#   A2  ViewModels/ imports no AppKit, SwiftUI or Cocoa
#   A3  Views/ imports no AIDevClient
#   A4  Views/ names no Model service type
#   A5  NEOKit/Sources/NEOCore/ imports only Foundation
#   A6  only Views/PanelHotKey.swift imports Carbon (spec 006 research P9, CLAUDE.md rule 8)
#   A7  only Views/SystemNotifications.swift imports UserNotifications (spec 007 research N9, CLAUDE.md rule 9)
#
# Usage: scripts/check-architecture.sh [ROOT]   (ROOT defaults to the repository)
# Exit: 0 no violations, 1 at least one violation, 2 usage error or no ROOT/macos/NEO.

set -euo pipefail

if [ "$#" -gt 1 ]; then
	echo "usage: $0 [ROOT]" >&2
	exit 2
fi
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
app="$root/macos/NEO"
core="$root/macos/NEOKit/Sources/NEOCore"
if [ ! -d "$app" ]; then
	echo "G8: no macos/NEO under $root" >&2
	exit 2
fi

violations=0

report() { # file line rule text
	printf 'G8 FAIL: %s:%s: %s %s (ADR-007)\n' "${1#"$root"/}" "$2" "$3" "$4"
	violations=$((violations + 1))
}

# An import line, after optional attributes such as @preconcurrency or @_spi(X), in the forms
# `import M`, `import M.Sub` and `import <kind> M.Symbol`. $1 is the module pattern.
import_pattern() {
	printf '%s' "^[[:space:]]*(@[A-Za-z_][A-Za-z0-9_]*(\\([^)]*\\))?[[:space:]]+)*import[[:space:]]+((struct|class|enum|protocol|typealias|func|let|var)[[:space:]]+)?($1)([.[:space:]]|\$)"
}

# Lines of $2 matching the extended pattern $1, as "line:text"; comment lines are skipped.
matches() {
	{ grep -nE "$1" "$2" || true; } | { grep -vE '^[0-9]+:[[:space:]]*//' || true; }
}

swift_files() {
	find "$1" -type f -name '*.swift' | LC_ALL=C sort
}

# A0
while IFS= read -r file; do
	case "${file#"$app"/}" in
	App/* | Model/* | ViewModels/* | Views/*) ;;
	*) report "$file" 1 A0 "file is outside App/, Model/, ViewModels/ and Views/" ;;
	esac
done < <(swift_files "$app")

# A1, A2: no UI framework in Model/ or ViewModels/.
ui_import="$(import_pattern 'AppKit|SwiftUI|Cocoa')"
for layer in Model:A1:"a Model file imports AppKit, SwiftUI or Cocoa" \
	ViewModels:A2:"a ViewModel imports AppKit, SwiftUI or Cocoa"; do
	folder="${layer%%:*}"
	rest="${layer#*:}"
	rule="${rest%%:*}"
	text="${rest#*:}"
	[ -d "$app/$folder" ] || continue
	while IFS= read -r file; do
		while IFS=: read -r line _; do
			report "$file" "$line" "$rule" "$text"
		done < <(matches "$ui_import" "$file")
	done < <(swift_files "$app/$folder")
done

# A3, A4: views reach the Model only through ViewModels.
client_import="$(import_pattern 'AIDevClient')"
model_types='(^|[^A-Za-z0-9_])(StatusRefresher|ObservationSettings|ObservationPreferences|LiveUpdater|LiveUpdating|ShortcutSettings|ShortcutPreferences|NotificationSettings|NotificationPreferences|GuideReader|ApproverSettings|ApproverPreferences|ApproverSource|DecisionService)([^A-Za-z0-9_]|$)'
if [ -d "$app/Views" ]; then
	while IFS= read -r file; do
		while IFS=: read -r line _; do
			report "$file" "$line" A3 "a view imports AIDevClient"
		done < <(matches "$client_import" "$file")
		while IFS=: read -r line _; do
			report "$file" "$line" A4 "a view refers to a Model service type"
		done < <(matches "$model_types" "$file")
	done < <(swift_files "$app/Views")
fi

# A5: NEOCore imports only Foundation.
any_import="$(import_pattern '[A-Za-z_][A-Za-z0-9_]*')"
foundation_import="$(import_pattern 'Foundation')"
if [ -d "$core" ]; then
	while IFS= read -r file; do
		while IFS=: read -r line content; do
			if ! grep -qE "$foundation_import" <<<"$content"; then
				report "$file" "$line" A5 "NEOCore imports something other than Foundation"
			fi
		done < <(matches "$any_import" "$file")
	done < <(swift_files "$core")
fi

# A6: the global hot key is the only use of Carbon.
carbon_import="$(import_pattern 'Carbon')"
while IFS= read -r file; do
	[ "$file" = "$app/Views/PanelHotKey.swift" ] && continue
	while IFS=: read -r line _; do
		report "$file" "$line" A6 "only Views/PanelHotKey.swift may import Carbon"
	done < <(matches "$carbon_import" "$file")
done < <(swift_files "$root/macos")

# A7: one adapter talks to macOS's notifications, so one file asks for the permission.
notifications_import="$(import_pattern 'UserNotifications')"
while IFS= read -r file; do
	[ "$file" = "$app/Views/SystemNotifications.swift" ] && continue
	while IFS=: read -r line _; do
		report "$file" "$line" A7 "only Views/SystemNotifications.swift may import UserNotifications"
	done < <(matches "$notifications_import" "$file")
done < <(swift_files "$root/macos")

if [ "$violations" -ne 0 ]; then
	exit 1
fi
echo "G8 architecture rules: OK"
