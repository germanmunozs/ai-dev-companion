#!/bin/sh
# Captures real ai-dev outputs into fixtures/ai-dev/<version>/ (spec 001 research R16 and
# contracts/fixtures-and-fake.md; spec 002 research W13 for the watch/ cases; spec 004 research E10 for
# the workflow-next/ and doctor/ cases). Developer tool; NEO itself never runs it.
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
	report="$(cd "$project" && "$aidev" "$@")" || die "ai-dev $* failed: $report"
	case "$report" in
	*'"outcome":"transition_applied"'*) ;;
	*) die "ai-dev $* did not report transition_applied: $report" ;;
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
# A feature whose required artifact is gone: planned, then plan.md deleted, so workflow next reports
# artifacts_inconsistent (spec 004 research E10).
mkdir "$project/specs/artifacts-inconsistent"
printf '# artifacts-inconsistent\n\nFixture artifact.\n' >"$project/specs/artifacts-inconsistent/spec.md"
approve artifacts-inconsistent specified
printf '# artifacts-inconsistent\n\nFixture artifact.\n' >"$project/specs/artifacts-inconsistent/plan.md"
approve artifacts-inconsistent planned
rm "$project/specs/artifacts-inconsistent/plan.md"
# A malformed record: the state field is not one of the seven canonical tokens.
mkdir "$project/specs/state-invalid"
printf '{"state": "not-a-state"}\n' >"$project/specs/state-invalid/workflow-state.json"

if [ -n "$keep" ]; then
	echo "Project kept in $project (features: draft specified planned tasked implemented approved abandoned artifacts-inconsistent state-invalid)"
	exit 0
fi

# Captures one case: directory, then the arguments after the executable. The command runs in
# $capture_dir: the throw-away project unless a case sets it.
capture_dir="$project"
capture() {
	dir="$1"
	shift
	mkdir -p "$dir"
	: >"$dir/argv"
	for arg in "$@"; do
		printf '%s\n' "$arg" >>"$dir/argv"
	done
	set +e
	(cd "$capture_dir" && "$aidev" "$@" >"$dir/stdout" 2>"$dir/stderr")
	code=$?
	set -e
	printf '%s\n' "$code" >"$dir/exit"
}

# Fails unless case $1 exited with code $2 and its standard output contains the text $3, or is empty
# when $3 is empty.
check_case() {
	code="$(cat "$1/exit")"
	if [ -z "$3" ]; then
		[ "$code" = "$2" ] && [ ! -s "$1/stdout" ] ||
			die "case $1: got exit $code; expected $2 and no output"
	else
		[ "$code" = "$2" ] && grep -qF -- "$3" "$1/stdout" ||
			die "case $1: got exit $code; expected $2 and output containing $3"
	fi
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

# --- ai-dev workflow next (spec 004, research E1 and E10) ---

next_dir="$out/workflow-next"
for case in draft specified planned tasked implemented; do
	capture "$next_dir/$case" workflow next --format json -- "$case"
	check_case "$next_dir/$case" 0 '"outcome":"step_recommended"'
done
for case in approved abandoned; do
	capture "$next_dir/$case" workflow next --format json -- "$case"
	check_case "$next_dir/$case" 0 '"outcome":"workflow_terminal"'
done
capture "$next_dir/artifacts-inconsistent" workflow next --format json -- artifacts-inconsistent
check_case "$next_dir/artifacts-inconsistent" 1 '"outcome":"artifacts_inconsistent"'
capture "$next_dir/feature-unknown" workflow next --format json -- feature-unknown
check_case "$next_dir/feature-unknown" 1 '"outcome":"feature_unknown"'
capture "$next_dir/state-invalid" workflow next --format json -- state-invalid
check_case "$next_dir/state-invalid" 1 '"outcome":"state_invalid"'
capture "$next_dir/usage-whitespace-id" workflow next --format json -- " "
check_case "$next_dir/usage-whitespace-id" 2 ""

# --- ai-dev doctor (spec 004, research E3 and E10) ---

doctor_dir="$out/doctor"
# The throw-away project is not a Git repository, so the repository checks fail.
capture "$doctor_dir/not-a-repository" doctor --format json
check_case "$doctor_dir/not-a-repository" 1 '"id":"git-repository","name":"Current Git Repository","area":"Repository","status":"fail"'
# This repository has Claude's Spec Kit integration only, so exactly codex-integration fails. doctor
# only reads; it changes nothing here.
capture_dir="$repo"
capture "$doctor_dir/codex-integration-only" doctor --format json
capture_dir="$project"
check_case "$doctor_dir/codex-integration-only" 1 '"id":"codex-integration","name":"Codex Spec Kit Integration","area":"Repository","status":"fail"'
failing="$(grep -o '"status":"fail"' "$doctor_dir/codex-integration-only/stdout" | wc -l | tr -d ' ')"
[ "$failing" = 1 ] || die "case codex-integration-only: $failing failing checks; expected exactly 1"

# --- ai-dev watch (spec 002, research W13, specs/002-watch-manual-path/contracts/fixtures-and-fake.md) ---

# Event type of one NDJSON line: the envelope's "type" member, which ai-dev prints before "data".
event_type() {
	printf '%s\n' "$1" | grep -o '"type":"[a-z_]*"' | head -n 1 | sed 's/"type":"\(.*\)"/\1/'
}

# Fails unless case $1 has first event type $2, last event type $3 ("" = no event) and exit code $4.
check_watch_case() {
	dir="$1"
	first=""
	last=""
	if [ -s "$dir/stdout" ]; then
		first="$(event_type "$(head -n 1 "$dir/stdout")")"
		last="$(event_type "$(tail -n 1 "$dir/stdout")")"
	fi
	code="$(cat "$dir/exit")"
	[ "$first" = "$2" ] && [ "$last" = "$3" ] && [ "$code" = "$4" ] ||
		die "watch case $(basename "$dir"): got first '$first', last '$last', exit $code; expected '$2', '$3', $4"
}

watch_dir="$out/watch"
capture "$watch_dir/help" watch --help
check_watch_case "$watch_dir/help" "" "" 0
# --once is used only to capture; NEO never passes it.
capture "$watch_dir/snapshot-implemented" watch --format json --once --feature implemented
check_watch_case "$watch_dir/snapshot-implemented" snapshot snapshot 0
capture "$watch_dir/snapshot-feature-unknown" watch --format json --once --feature feature-unknown
check_watch_case "$watch_dir/snapshot-feature-unknown" snapshot snapshot 0
# The element after --feature is its value even when it starts with "-".
capture "$watch_dir/snapshot-option-like-id" watch --format json --once --feature --help
check_watch_case "$watch_dir/snapshot-option-like-id" snapshot snapshot 0
capture "$watch_dir/snapshot-state-invalid" watch --format json --once --feature state-invalid
check_watch_case "$watch_dir/snapshot-state-invalid" snapshot snapshot 0
capture "$watch_dir/usage-dotdot" watch --format json --once --feature ..
check_watch_case "$watch_dir/usage-dotdot" "" "" 2
# research W12: ai-dev v0.5.2 reports internal_error here, where its contract describes a usage error.
capture "$watch_dir/whitespace-id" watch --format json --once --feature " "
check_watch_case "$watch_dir/whitespace-id" watch_stopped watch_stopped 2

# approval-live, captured last because it moves `implemented` to `approved`: a live watch while ai-dev
# approves the feature, then SIGTERM. The events between the state change and the stop vary with timing.
live="$watch_dir/approval-live"
mkdir -p "$live"
printf '%s\n' watch --format json --feature implemented >"$live/argv"
(cd "$project" && exec "$aidev" watch --format json --feature implemented >"$live/stdout" 2>"$live/stderr") &
watcher=$!

# Waits up to 20 s until the file $1 has a line of event type $2.
wait_for_event() {
	tries=0
	until grep -q "\"type\":\"$2\"" "$1" 2>/dev/null; do
		tries=$((tries + 1))
		if [ "$tries" -gt 100 ]; then
			kill -TERM "$watcher" 2>/dev/null || true
			die "approval-live: no $2 event within 20 s"
		fi
		sleep 0.2
	done
}

wait_for_event "$live/stdout" snapshot
approve implemented approved
wait_for_event "$live/stdout" workflow_state_changed
kill -TERM "$watcher"
set +e
wait "$watcher"
code=$?
set -e
printf '%s\n' "$code" >"$live/exit"
check_watch_case "$live" snapshot watch_stopped 0
grep -q '"human_gate":{' "$live/stdout" || die "approval-live: the state change carries no human_gate"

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

## \`watch/\` (spec 002)

Each \`watch/<case>/stdout\` holds NDJSON (\`ai-dev.watch/v1\`), one event per line, as ai-dev printed it.
\`time\`, \`project\` and artifact dates are real values; tests never compare them.

| Case | Arguments after \`ai-dev\` | Content |
|---|---|---|
| \`help\` | \`watch --help\` | exit 0; help text on standard output |
| \`snapshot-implemented\` | \`watch --format json --once --feature implemented\` | one \`snapshot\`, exit 0 |
| \`snapshot-feature-unknown\` | \`watch --format json --once --feature feature-unknown\` | \`snapshot\` with \`feature_unknown\`, exit 0 |
| \`snapshot-option-like-id\` | \`watch --format json --once --feature --help\` | \`snapshot\` with \`--help\` as \`feature_unknown\`, exit 0 |
| \`snapshot-state-invalid\` | \`watch --format json --once --feature state-invalid\` | \`snapshot\` with \`state_invalid\`, exit 0 |
| \`usage-dotdot\` | \`watch --format json --once --feature ..\` | no event; usage on standard error; exit 2 |
| \`whitespace-id\` | \`watch --format json --once --feature " "\` | \`watch_stopped\` \`internal_error\`, exit 2 (spec 002 research W12) |
| \`approval-live\` | \`watch --format json --feature implemented\` | live run while the script approved \`implemented\` → \`approved\`, then SIGTERM: \`snapshot\`, \`workflow_state_changed\` with \`human_gate\`, other events depending on timing, \`watch_stopped\` \`signal\`; exit 0 |

\`--once\` is used only to capture; NEO never passes it.

## \`workflow-next/\` (spec 004)

Each case runs \`workflow next --format json -- <case>\` in the throw-away project.

| Case | Content |
|---|---|
| \`draft\`, \`specified\`, \`planned\`, \`tasked\`, \`implemented\` | \`step_recommended\`, exit 0 |
| \`approved\`, \`abandoned\` | \`workflow_terminal\`, exit 0 |
| \`artifacts-inconsistent\` | a \`planned\` feature whose \`plan.md\` the script deleted: \`artifacts_inconsistent\`, exit 1 |
| \`feature-unknown\` | \`feature_unknown\`, exit 1 |
| \`state-invalid\` | \`state_invalid\`, exit 1 |
| \`usage-whitespace-id\` | id \`" "\`: no output, usage on standard error, exit 2 |

## \`doctor/\` (spec 004)

| Case | Content |
|---|---|
| \`not-a-repository\` | \`doctor --format json\` in the throw-away project, which is not a Git repository: \`not_ready\`, exit 1 |
| \`codex-integration-only\` | \`doctor --format json\` in this repository, which has Claude's Spec Kit integration only: \`not_ready\` with only \`codex-integration\` failing, exit 1 |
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

## \`watch/\` (spec 002)

Cada \`watch/<caso>/stdout\` contiene NDJSON (\`ai-dev.watch/v1\`), un evento por línea, tal como lo
imprimió ai-dev. \`time\`, \`project\` y las fechas de artefactos son valores reales; los tests nunca los
comparan.

| Caso | Argumentos tras \`ai-dev\` | Contenido |
|---|---|---|
| \`help\` | \`watch --help\` | exit 0; texto de ayuda en la salida estándar |
| \`snapshot-implemented\` | \`watch --format json --once --feature implemented\` | un \`snapshot\`, exit 0 |
| \`snapshot-feature-unknown\` | \`watch --format json --once --feature feature-unknown\` | \`snapshot\` con \`feature_unknown\`, exit 0 |
| \`snapshot-option-like-id\` | \`watch --format json --once --feature --help\` | \`snapshot\` con \`--help\` como \`feature_unknown\`, exit 0 |
| \`snapshot-state-invalid\` | \`watch --format json --once --feature state-invalid\` | \`snapshot\` con \`state_invalid\`, exit 0 |
| \`usage-dotdot\` | \`watch --format json --once --feature ..\` | sin eventos; uso en la salida de error; exit 2 |
| \`whitespace-id\` | \`watch --format json --once --feature " "\` | \`watch_stopped\` \`internal_error\`, exit 2 (research W12 de la spec 002) |
| \`approval-live\` | \`watch --format json --feature implemented\` | ejecución en vivo mientras el script aprobaba \`implemented\` → \`approved\`, y luego SIGTERM: \`snapshot\`, \`workflow_state_changed\` con \`human_gate\`, otros eventos según el momento, \`watch_stopped\` \`signal\`; exit 0 |

\`--once\` solo se usa para capturar; NEO nunca lo pasa.

## \`workflow-next/\` (spec 004)

Cada caso ejecuta \`workflow next --format json -- <caso>\` en el proyecto desechable.

| Caso | Contenido |
|---|---|
| \`draft\`, \`specified\`, \`planned\`, \`tasked\`, \`implemented\` | \`step_recommended\`, exit 0 |
| \`approved\`, \`abandoned\` | \`workflow_terminal\`, exit 0 |
| \`artifacts-inconsistent\` | una feature \`planned\` cuyo \`plan.md\` borró el script: \`artifacts_inconsistent\`, exit 1 |
| \`feature-unknown\` | \`feature_unknown\`, exit 1 |
| \`state-invalid\` | \`state_invalid\`, exit 1 |
| \`usage-whitespace-id\` | id \`" "\`: sin salida, uso en la salida de error, exit 2 |

## \`doctor/\` (spec 004)

| Caso | Contenido |
|---|---|
| \`not-a-repository\` | \`doctor --format json\` en el proyecto desechable, que no es un repositorio Git: \`not_ready\`, exit 1 |
| \`codex-integration-only\` | \`doctor --format json\` en este repositorio, que solo tiene la integración de Spec Kit de Claude: \`not_ready\` y solo falla \`codex-integration\`, exit 1 |
EOF

echo "Captured ai-dev $version into $out"
