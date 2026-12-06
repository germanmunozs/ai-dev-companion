#!/bin/sh
# Captures real ai-dev outputs into fixtures/ai-dev/<version>/ (research R16,
# contracts/fixtures-and-fake.md). Developer tool; NEO itself never runs it.
#
# It builds a throw-away project in a temporary directory with one feature per
# workflow state, advanced only with ai-dev's own `workflow approve` and
# `workflow abandon` and the fixture approver fixtures@example.invalid (the
# reserved .invalid domain marks these records as test data, never approvals of
# real work). The temporary project is deleted on exit.
#
# Usage:
#   scripts/capture-fixtures.sh AIDEV             capture into fixtures/ai-dev/<version>/
#   scripts/capture-fixtures.sh --keep-project DIR AIDEV
#                                                 only build the project in DIR (new or
#                                                 empty) and keep it (quickstart M4/M6)
# AIDEV is the absolute path of an installed ai-dev.

set -eu

usage() {
	echo "usage: scripts/capture-fixtures.sh [--keep-project DIR] /absolute/path/to/ai-dev" >&2
	exit 2
}

die() {
	echo "capture-fixtures: $*" >&2
	exit 1
}

keep=""
if [ "${1:-}" = "--keep-project" ]; then
	[ $# -eq 3 ] || usage
	keep="$2"
	shift 2
fi
[ $# -eq 1 ] || usage
aidev="$1"
case "$aidev" in
/*) ;;
*) die "the ai-dev path must be absolute: $aidev" ;;
esac
[ -f "$aidev" ] && [ -x "$aidev" ] || die "not an executable file: $aidev"

repo="$(cd "$(dirname "$0")/.." && pwd)"
approver="fixtures@example.invalid"
reason="fixture capture"

project=""
cleanup() {
	if [ -z "$keep" ] && [ -n "$project" ]; then
		rm -rf "$project"
	fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

if [ -n "$keep" ]; then
	case "$keep" in
	/*) ;;
	*) keep="$(pwd)/$keep" ;;
	esac
	mkdir -p "$keep"
	[ -z "$(ls -A "$keep")" ] || die "the project directory must be new or empty: $keep"
	project="$keep"
else
	project="$(mktemp -d "${TMPDIR:-/tmp}/neo-fixtures.XXXXXX")"
fi

# Runs ai-dev in the project and fails unless the JSON report says transition_applied.
transition() {
	out="$(cd "$project" && "$aidev" "$@")" || die "ai-dev $* failed: $out"
	case "$out" in
	*'"outcome":"transition_applied"'*) ;;
	*) die "ai-dev $* did not report transition_applied: $out" ;;
	esac
}

approve() { # feature target
	transition workflow approve --format json --approver "$approver" --reason "$reason" "$1" "$2"
}

# The artifact each approval target requires (ai-dev 005 FR-010 through
# specs/006-human-gates/contracts/sdd-missingartifacts.md): spec.md for
# specified, plan.md for planned, tasks.md for tasked and later.
artifact_for() {
	case "$1" in
	specified) echo spec.md ;;
	planned) echo plan.md ;;
	*) echo tasks.md ;;
	esac
}

# Builds feature $1 and approves it along the path up to state $1.
build_feature() {
	id="$1"
	mkdir "$project/specs/$id"
	for target in specified planned tasked implemented approved; do
		[ "$id" = "draft" ] && return 0
		printf '# %s\n\nFixture artifact.\n' "$id" >"$project/specs/$id/$(artifact_for "$target")"
		approve "$id" "$target"
		[ "$target" = "$id" ] && return 0
	done
}

mkdir "$project/specs"
for state in draft specified planned tasked implemented approved; do
	build_feature "$state"
done
mkdir "$project/specs/abandoned"
transition workflow abandon --format json --approver "$approver" --reason "$reason" abandoned abandoned
# A malformed record: the state field is not one of the seven canonical tokens.
mkdir "$project/specs/state-invalid"
printf '{"state": "not-a-state"}\n' >"$project/specs/state-invalid/workflow-state.json"

if [ -n "$keep" ]; then
	echo "Project kept in $project (features: draft specified planned tasked implemented approved abandoned state-invalid)"
	exit 0
fi

# Captures one case: directory, then the arguments after the executable.
capture() {
	dir="$1"
	shift
	mkdir -p "$dir"
	: >"$dir/argv"
	for arg in "$@"; do
		printf '%s\n' "$arg" >>"$dir/argv"
	done
	set +e
	(cd "$project" && "$aidev" "$@" >"$dir/stdout" 2>"$dir/stderr")
	code=$?
	set -e
	printf '%s\n' "$code" >"$dir/exit"
}

version_json="$(cd "$project" && "$aidev" version --format json)" || die "ai-dev version failed"
version="$(printf '%s' "$version_json" | sed -n 's/.*"version":"\([^"]*\)".*/\1/p')"
commit="$(printf '%s' "$version_json" | sed -n 's/.*"commit":"\([^"]*\)".*/\1/p')"
platform="$(printf '%s' "$version_json" | sed -n 's/.*"platform":"\([^"]*\)".*/\1/p')"
# The version names a directory: accept only vMAJOR.MINOR.PATCH with safe characters.
printf '%s\n' "$version" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+[0-9A-Za-z.+-]*$' ||
	die "unexpected version: $version"

out="$repo/fixtures/ai-dev/$version"
rm -rf "$out"
mkdir -p "$out"

capture "$out/version" version --format json
# The feature id always follows `--`, as NEO passes it (FR-010, FR-011).
for case in draft specified planned tasked implemented approved abandoned feature-unknown state-invalid; do
	capture "$out/workflow-state/$case" workflow state --format json -- "$case"
done
capture "$out/workflow-state/usage-whitespace-id" workflow state --format json -- " "
# An id that looks like an option is still read as an id after `--`.
capture "$out/workflow-state/option-like-id" workflow state --format json -- --help

date="$(date -u '+%Y-%m-%d')"
command="scripts/capture-fixtures.sh $aidev"

cat >"$out/README.md" <<EOF
# Real ai-dev fixtures: $version

Captured from a real ai-dev by \`scripts/capture-fixtures.sh\` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
Never edit these files by hand; capture them again instead.

| Item | Value |
|---|---|
| ai-dev version | $version |
| ai-dev commit | $commit |
| Platform | $platform |
| Capture date (UTC) | $date |
| Command | \`$command\` |

Each case directory holds \`argv\` (arguments after the executable, one per line), \`stdout\` and
\`stderr\` (byte for byte) and \`exit\` (exit code, decimal, newline). The commands ran in a throw-away
project with one feature per workflow state, advanced with \`workflow approve\` and \`workflow abandon\`
by the fixture approver \`$approver\`; \`state-invalid\` has a malformed record written by the script.
The project was deleted after the capture.
EOF

cat >"$out/README.es.md" <<EOF
# Fixtures reales de ai-dev: $version

Capturados de un ai-dev real con \`scripts/capture-fixtures.sh\` (research R16,
[contracts/fixtures-and-fake.md](../../../specs/001-notch-prototype/contracts/fixtures-and-fake.md)).
No edites estos archivos a mano; vuelve a capturarlos.

| Dato | Valor |
|---|---|
| Versión de ai-dev | $version |
| Commit de ai-dev | $commit |
| Plataforma | $platform |
| Fecha de captura (UTC) | $date |
| Comando | \`$command\` |

Cada directorio de caso contiene \`argv\` (los argumentos tras el ejecutable, uno por línea), \`stdout\`
y \`stderr\` (byte a byte) y \`exit\` (código de salida, en decimal, con salto de línea). Los comandos se
ejecutaron en un proyecto desechable con una feature por estado de workflow, avanzadas con
\`workflow approve\` y \`workflow abandon\` por el aprobador de fixtures \`$approver\`; \`state-invalid\`
tiene un registro mal formado escrito por el script. El proyecto se borró tras la captura.
EOF

echo "Captured ai-dev $version into $out"
