#!/bin/sh
# Captures real ai-dev outputs into fixtures/ai-dev/<version>/ (spec 001 research R16 and
# contracts/fixtures-and-fake.md; spec 002 research W13 for the watch/ cases; spec 004 research E10 for
# the workflow-next/ and doctor/ cases; spec 005 research F2-F7 and F10 for workflow-guide/, setup-show/,
# agents/, agent-select/, agent-run/, workflow-approve/ and workflow-abandon/). Developer tool; NEO
# itself never runs it.
#
# It never starts a coding agent: every agent-run case fails before launch (spec 005 research F6), and
# no instruction is ever passed to an agent that `ai-dev agents` reports as available.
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
# Copies of the throw-away project for the cases that change it (spec 005 research F10).
copies=""
cleanup() {
	if [ -z "$keep" ] && [ -n "$project" ]; then
		rm -rf "$project"
	fi
	if [ -n "$copies" ]; then
		rm -rf "$copies"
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

# The project that transition, approve and build_feature act on: the throw-away project unless a
# section sets it to one of its copies.
work="$project"

# Runs ai-dev in $work and fails unless the JSON report says transition_applied.
transition() {
	report="$(cd "$work" && "$aidev" "$@")" || die "ai-dev $* failed: $report"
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

# Builds feature $1 in $work and approves it along the path up to state $2.
build_to() {
	id="$1"
	mkdir "$work/specs/$id"
	for target in specified planned tasked implemented approved; do
		[ "$2" = "draft" ] && return 0
		printf '# %s\n\nFixture artifact.\n' "$id" >"$work/specs/$id/$(artifact_for "$target")"
		approve "$id" "$target"
		[ "$target" = "$2" ] && return 0
	done
}

# Builds feature $1 and approves it along the path up to state $1.
build_feature() {
	build_to "$1" "$1"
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
	(cd "$capture_dir" && "$aidev" "$@" </dev/null >"$dir/stdout" 2>"$dir/stderr")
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

# --- spec 005: the rest of the adapter (research F2-F7, F10) ---
#
# These sections run before the watch cases, which move `implemented` to `approved`. Every case that
# changes a project runs in a copy, made before any change, so the cases above and below stay valid.

copies="$(mktemp -d "${TMPDIR:-/tmp}/neo-fixture-copies.XXXXXX")"
# Copies the throw-away project to $copies/$1 and prints the copy's path.
copy_project() {
	cp -R "$project" "$copies/$1"
	printf '%s\n' "$copies/$1"
}
configured_warning="$(copy_project configured-warning)"
configured="$(copy_project configured)"
invalid="$(copy_project configuration-invalid)"
gates="$(copy_project gates)"

# --- ai-dev agents (spec 005 research F4) ---

agents_dir="$out/agents"
capture "$agents_dir/listing" agents --format json
check_case "$agents_dir/listing" 0 '"agents":['
capture "$agents_dir/usage-extra-argument" agents --format json extra
check_case "$agents_dir/usage-extra-argument" 2 ""

# The first agent the listing reports as unavailable (research F6). Without one, the cases that need an
# agent that is not installed cannot be captured safely, so the script stops.
unavailable="$(grep -o '"id":"[a-z0-9-]*","display_label":"[^"]*","availability":"unavailable"' "$agents_dir/listing/stdout" |
	head -n 1 | sed 's/^"id":"\([a-z0-9-]*\)".*/\1/')"
[ -n "$unavailable" ] ||
	die "ai-dev agents reports no unavailable agent; the agent-unavailable cases need one (spec 005 research F6)"

# --- ai-dev setup show (spec 005 research F3) ---

# Writes a configuration in copy $1 with ai-dev's own `setup apply`: claude-code and agent $2 chosen,
# implementation and remediation assigned to $2, the other roles to claude-code.
setup_apply() {
	report="$(cd "$1" && "$aidev" setup apply --format json --agent claude-code --agent "$2" \
		--role specification=claude-code --role planning=claude-code --role "implementation=$2" \
		--role review=claude-code --role "remediation=$2" </dev/null)" ||
		die "ai-dev setup apply failed in $1: $report"
	case "$report" in
	*'"outcome":"configuration_written"'*) ;;
	*) die "ai-dev setup apply did not report configuration_written: $report" ;;
	esac
}
setup_apply "$configured_warning" "$unavailable"
setup_apply "$configured" codex-cli
# The only file the script writes by hand for these cases, in a copy (research F10).
mkdir -p "$invalid/.ai-dev"
printf '{"schema_version":"ai-dev.agents/v1","agents":["nope"],"roles":{}}\n' >"$invalid/.ai-dev/agents.json"

setup_dir="$out/setup-show"
capture "$setup_dir/not-configured" setup show --format json
check_case "$setup_dir/not-configured" 0 '"outcome":"not_configured","source":"built_in"'
capture "$setup_dir/usage-extra-argument" setup show --format json extra
check_case "$setup_dir/usage-extra-argument" 2 ""
capture_dir="$configured_warning"
capture "$setup_dir/configured-warning" setup show --format json
check_case "$setup_dir/configured-warning" 0 "\"warnings\":[\"chosen_agent_unavailable:$unavailable\"]"
capture_dir="$configured"
capture "$setup_dir/configured" setup show --format json
check_case "$setup_dir/configured" 0 '"outcome":"configured","source":"project"'
check_case "$setup_dir/configured" 0 '"warnings":[]'
capture_dir="$invalid"
capture "$setup_dir/configuration-invalid" setup show --format json
check_case "$setup_dir/configuration-invalid" 1 '"outcome":"configuration_invalid"'
capture_dir="$project"

# --- ai-dev workflow guide (spec 005 research F2) ---

guide_dir="$out/workflow-guide"
for case in draft specified planned tasked implemented; do
	capture "$guide_dir/$case" workflow guide --format json -- "$case"
	check_case "$guide_dir/$case" 0 '"outcome":"step_recommended"'
done
for case in approved abandoned; do
	capture "$guide_dir/$case" workflow guide --format json -- "$case"
	check_case "$guide_dir/$case" 0 '"outcome":"workflow_terminal"'
done
capture "$guide_dir/artifacts-inconsistent" workflow guide --format json -- artifacts-inconsistent
check_case "$guide_dir/artifacts-inconsistent" 1 '"outcome":"artifacts_inconsistent"'
capture "$guide_dir/feature-unknown" workflow guide --format json -- feature-unknown
check_case "$guide_dir/feature-unknown" 1 '"outcome":"feature_unknown"'
capture "$guide_dir/state-invalid" workflow guide --format json -- state-invalid
check_case "$guide_dir/state-invalid" 1 '"outcome":"state_invalid"'
capture "$guide_dir/usage-whitespace-id" workflow guide --format json -- " "
check_case "$guide_dir/usage-whitespace-id" 2 ""
capture_dir="$configured_warning"
capture "$guide_dir/agent-unavailable" workflow guide --format json -- tasked
check_case "$guide_dir/agent-unavailable" 0 "\"agent\":\"$unavailable\",\"agent_availability\":\"unavailable\""
capture_dir="$invalid"
capture "$guide_dir/configuration-invalid" workflow guide --format json -- tasked
check_case "$guide_dir/configuration-invalid" 0 '"agent_availability":"configuration_invalid"'
capture_dir="$project"

# --- ai-dev agent select (spec 005 research F5) ---

select_dir="$out/agent-select"
capture "$select_dir/role-selected" agent select --format json -- specification
check_case "$select_dir/role-selected" 0 '"outcome":"role_selected"'
capture "$select_dir/role-unsupported" agent select --format json -- Implementation
check_case "$select_dir/role-unsupported" 1 '"outcome":"role_unsupported"'
capture "$select_dir/usage-whitespace-role" agent select --format json -- " "
check_case "$select_dir/usage-whitespace-role" 2 ""
capture_dir="$configured_warning"
capture "$select_dir/agent-unavailable" agent select --format json -- implementation
check_case "$select_dir/agent-unavailable" 1 "\"mapped_agent_id\":\"$unavailable\",\"outcome\":\"agent_unavailable\""
capture_dir="$invalid"
capture "$select_dir/configuration-invalid" agent select --format json -- planning
check_case "$select_dir/configuration-invalid" 1 '"outcome":"configuration_invalid"'
capture_dir="$project"

# --- ai-dev agent run: only failures before launch (spec 005 research F6) ---

run_dir="$out/agent-run"
capture "$run_dir/unsupported-agent" agent run --format json no-such-agent hi
check_case "$run_dir/unsupported-agent" 1 '"explanation":"unsupported agent: no-such-agent"'
# The listing above reports $unavailable as unavailable, so ai-dev refuses before starting anything.
capture "$run_dir/unavailable-agent" agent run --format json "$unavailable" hi
check_case "$run_dir/unavailable-agent" 1 "\"explanation\":\"agent unavailable: $unavailable"
# No instruction, and standard input is /dev/null: ai-dev refuses before starting the agent.
capture "$run_dir/missing-instruction" agent run --format json claude-code
check_case "$run_dir/missing-instruction" 1 '"explanation":"instruction required"'
capture "$run_dir/usage-no-agent" agent run --format json
check_case "$run_dir/usage-no-agent" 2 ""

# --- ai-dev workflow approve and abandon, in a copy (spec 005 research F7) ---

work="$gates"
capture_dir="$gates"
build_to approve-implemented implemented
mkdir "$gates/specs/approve-draft" "$gates/specs/abandon-draft"
printf '# approve-draft\n\nFixture artifact.\n' >"$gates/specs/approve-draft/spec.md"

approve_dir="$out/workflow-approve"
capture "$approve_dir/transition-applied" workflow approve --format json --approver "$approver" --reason "$reason" -- approve-implemented approved
check_case "$approve_dir/transition-applied" 0 '"outcome":"transition_applied","decision":"approval"'
capture "$approve_dir/transition-applied-no-reason" workflow approve --format json --approver "$approver" -- approve-draft specified
check_case "$approve_dir/transition-applied-no-reason" 0 '"outcome":"transition_applied","decision":"approval"'
capture "$approve_dir/transition-invalid" workflow approve --format json --approver "$approver" -- approved specified
check_case "$approve_dir/transition-invalid" 1 '"outcome":"transition_invalid"'
capture "$approve_dir/artifacts-missing" workflow approve --format json --approver "$approver" -- planned tasked
check_case "$approve_dir/artifacts-missing" 1 '"outcome":"artifacts_missing"'
capture "$approve_dir/target-unsupported" workflow approve --format json --approver "$approver" -- draft reviewing
check_case "$approve_dir/target-unsupported" 1 '"outcome":"target_unsupported"'
capture "$approve_dir/feature-unknown" workflow approve --format json --approver "$approver" -- feature-unknown specified
check_case "$approve_dir/feature-unknown" 1 '"outcome":"feature_unknown"'
capture "$approve_dir/state-invalid" workflow approve --format json --approver "$approver" -- state-invalid specified
check_case "$approve_dir/state-invalid" 1 '"outcome":"state_invalid"'
capture "$approve_dir/usage-no-approver" workflow approve --format json -- draft specified
check_case "$approve_dir/usage-no-approver" 2 ""
# approve never takes the target abandoned (ai-dev 006 contract, C-13).
capture "$approve_dir/usage-target-abandoned" workflow approve --format json --approver "$approver" -- draft abandoned
check_case "$approve_dir/usage-target-abandoned" 2 ""

abandon_dir="$out/workflow-abandon"
capture "$abandon_dir/transition-applied" workflow abandon --format json --approver "$approver" --reason "$reason" -- abandon-draft abandoned
check_case "$abandon_dir/transition-applied" 0 '"outcome":"transition_applied","decision":"abandonment"'
capture "$abandon_dir/transition-invalid" workflow abandon --format json --approver "$approver" --reason "$reason" -- approved abandoned
check_case "$abandon_dir/transition-invalid" 1 '"outcome":"transition_invalid"'
capture "$abandon_dir/feature-unknown" workflow abandon --format json --approver "$approver" --reason "$reason" -- feature-unknown abandoned
check_case "$abandon_dir/feature-unknown" 1 '"outcome":"feature_unknown"'
capture "$abandon_dir/state-invalid" workflow abandon --format json --approver "$approver" --reason "$reason" -- state-invalid abandoned
check_case "$abandon_dir/state-invalid" 1 '"outcome":"state_invalid"'
# abandon accepts only the target abandoned (C-13).
capture "$abandon_dir/usage-wrong-target" workflow abandon --format json --approver "$approver" --reason "$reason" -- draft planned
check_case "$abandon_dir/usage-wrong-target" 2 ""
capture "$abandon_dir/usage-no-reason" workflow abandon --format json --approver "$approver" -- draft abandoned
check_case "$abandon_dir/usage-no-reason" 2 ""
work="$project"
capture_dir="$project"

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
# --once with --feature is used only to capture; NEO passes --once for the whole project (spec 006 P1).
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

# The whole project, as NEO reads it (spec 006, research P1). An empty folder gives an empty list.
capture "$watch_dir/project-snapshot" watch --format json --once
check_watch_case "$watch_dir/project-snapshot" snapshot snapshot 0
empty="$(mktemp -d "${TMPDIR:-/tmp}/neo-fixtures-empty.XXXXXX")"
capture_dir="$empty"
capture "$watch_dir/project-empty" watch --format json --once
capture_dir="$project"
rmdir "$empty"
check_watch_case "$watch_dir/project-empty" snapshot snapshot 0
grep -q '"features":\[\]' "$watch_dir/project-empty/stdout" || die "project-empty: the list is not empty"

# approval-live, captured after every case that needs `implemented`, because it moves `implemented` to
# `approved`: a live watch while ai-dev approves the feature, then SIGTERM. The events between the state
# change and the stop vary with timing.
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
			die "$1: no $2 event within 20 s"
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

# project-approval-live: the same for the whole project, with a feature of its own (spec 006).
build_to waiting-review implemented
live="$watch_dir/project-approval-live"
mkdir -p "$live"
printf '%s\n' watch --format json >"$live/argv"
(cd "$project" && exec "$aidev" watch --format json >"$live/stdout" 2>"$live/stderr") &
watcher=$!
wait_for_event "$live/stdout" snapshot
approve waiting-review approved
wait_for_event "$live/stdout" workflow_state_changed
kill -TERM "$watcher"
set +e
wait "$watcher"
code=$?
set -e
printf '%s\n' "$code" >"$live/exit"
check_watch_case "$live" snapshot watch_stopped 0
grep -q '"human_gate":{' "$live/stdout" || die "project-approval-live: the state change carries no human_gate"

date="$(date -u '+%Y-%m-%d')"
# The README names the executable relative to the home directory, so no personal path is committed
# (spec 005 research F10).
case "$aidev" in
"$HOME"/*) shown_aidev="~${aidev#"$HOME"}" ;;
*) shown_aidev="$aidev" ;;
esac
command="scripts/capture-fixtures.sh $shown_aidev"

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

## \`watch/\` (specs 002 and 006)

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
| \`project-snapshot\` | \`watch --format json --once\` | one \`snapshot\` with every feature of the project, exit 0 |
| \`project-empty\` | \`watch --format json --once\` | the same in an empty folder: no features, exit 0 |
| \`project-approval-live\` | \`watch --format json\` | live run on the whole project while the script approved \`waiting-review\`, then SIGTERM; like \`approval-live\` |

\`--once --feature\` is used only to capture. NEO passes \`--once\` for the whole project (spec 006).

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

The coding-agent check, \`agents\` and \`setup-show\` report the agents found on the \`PATH\` of the shell that
ran the script, so they change when that \`PATH\` or the installed agents change.

## spec 005: \`workflow-guide/\`, \`setup-show/\`, \`agents/\`, \`agent-select/\`, \`agent-run/\`, \`workflow-approve/\`, \`workflow-abandon/\`

These cases come from spec 005 (research F2–F7 and F10).
- Cases that need a configuration or change a project ran in copies of the throw-away project, made
  before any change.
- The configurations were written with ai-dev's own \`setup apply\`, except \`configuration-invalid\`,
  whose \`.ai-dev/agents.json\` the script wrote by hand in its copy.
- \`$unavailable\` is the first agent that \`agents\` reported as unavailable on the capturing Mac.
- No case started a coding agent. Every \`agent-run\` case failed before launch, and no instruction was
  passed to an available agent.

### \`workflow-guide/\` (\`workflow guide --format json -- <id>\`)

| Case | Content |
|---|---|
| \`draft\`, \`specified\`, \`planned\`, \`tasked\`, \`implemented\` | \`step_recommended\` with the built-in roles, \`source\` \`built_in\`, exit 0 |
| \`approved\`, \`abandoned\` | \`workflow_terminal\`, exit 0 |
| \`artifacts-inconsistent\` | \`artifacts_inconsistent\` with \`missing_artifacts\`, exit 1 |
| \`feature-unknown\` | \`feature_unknown\`, exit 1 |
| \`state-invalid\` | \`state_invalid\`, exit 1 |
| \`agent-unavailable\` | \`tasked\` with \`implementation\` assigned to \`$unavailable\`: \`agent_availability\` \`unavailable\`, no \`run\` template, exit 0 |
| \`configuration-invalid\` | \`tasked\` with an invalid configuration: \`agent_availability\` \`configuration_invalid\`, no \`agent\`, exit 0 |
| \`usage-whitespace-id\` | id \`" "\`: no output, usage on standard error, exit 2 |

### \`setup-show/\` (\`setup show --format json\`)

| Case | Content |
|---|---|
| \`not-configured\` | \`not_configured\`, \`source\` \`built_in\`, exit 0 |
| \`configured-warning\` | \`configured\` with \`claude-code\` and \`$unavailable\` chosen: warning \`chosen_agent_unavailable:$unavailable\`, exit 0 |
| \`configured\` | \`configured\` with \`claude-code\` and \`codex-cli\` chosen, no warning, exit 0 |
| \`configuration-invalid\` | \`configuration_invalid\` with \`{code, value}\` reasons, no \`source\`, empty \`roles\`, exit 1 |
| \`usage-extra-argument\` | \`setup show --format json extra\`: no output, exit 2 |

### \`agents/\`

| Case | Content |
|---|---|
| \`listing\` | \`agents --format json\`: the catalog with each agent's availability on the capturing Mac, exit 0 |
| \`usage-extra-argument\` | \`agents --format json extra\`: no output, exit 2 |

### \`agent-select/\` (\`agent select --format json -- <role>\`)

| Case | Content |
|---|---|
| \`role-selected\` | \`specification\`: \`role_selected\`, exit 0 |
| \`agent-unavailable\` | \`implementation\` assigned to \`$unavailable\`: \`agent_unavailable\` with \`mapped_agent_id\`, exit 1 |
| \`role-unsupported\` | \`Implementation\`: \`role_unsupported\`, exit 1 |
| \`configuration-invalid\` | \`planning\` with an invalid configuration: \`configuration_invalid\`, exit 1 |
| \`usage-whitespace-role\` | role \`" "\`: no output, exit 2 |

### \`agent-run/\` (\`agent run --format json …\`)

| Case | Arguments after \`--format json\` | Content |
|---|---|---|
| \`unsupported-agent\` | \`no-such-agent hi\` | \`execution_failed\`, "unsupported agent", exit 1 |
| \`unavailable-agent\` | \`$unavailable hi\` | \`execution_failed\`, "agent unavailable", exit 1 |
| \`missing-instruction\` | \`claude-code\`, standard input empty | \`execution_failed\`, "instruction required", exit 1 |
| \`usage-no-agent\` | none | no output, exit 2 |

### \`workflow-approve/\` and \`workflow-abandon/\`

Each runs \`workflow approve\` or \`workflow abandon\` as \`workflow <verb> --format json --approver $approver [--reason "$reason"] -- <id> <target>\`.

| Case | Arguments after the options | Content |
|---|---|---|
| \`workflow-approve/transition-applied\` | \`approve-implemented approved\`, with a reason | \`transition_applied\`, decision \`approval\`, exit 0 |
| \`workflow-approve/transition-applied-no-reason\` | \`approve-draft specified\` | \`transition_applied\` without \`reason\`, exit 0 |
| \`workflow-approve/transition-invalid\` | \`approved specified\` | \`transition_invalid\`, exit 1 |
| \`workflow-approve/artifacts-missing\` | \`planned tasked\`, without \`tasks.md\` | \`artifacts_missing\`, exit 1 |
| \`workflow-approve/target-unsupported\` | \`draft reviewing\` | \`target_unsupported\`, exit 1 |
| \`workflow-approve/feature-unknown\`, \`state-invalid\` | \`<case> specified\` | that outcome, exit 1 |
| \`workflow-approve/usage-no-approver\` | no \`--approver\` | no output, exit 2 |
| \`workflow-approve/usage-target-abandoned\` | \`draft abandoned\` | no output, exit 2 (ai-dev 006 C-13) |
| \`workflow-abandon/transition-applied\` | \`abandon-draft abandoned\`, with a reason | \`transition_applied\`, decision \`abandonment\`, exit 0 |
| \`workflow-abandon/transition-invalid\` | \`approved abandoned\` | \`transition_invalid\`, exit 1 |
| \`workflow-abandon/feature-unknown\`, \`state-invalid\` | \`<case> abandoned\` | that outcome, exit 1 |
| \`workflow-abandon/usage-wrong-target\` | \`draft planned\` | no output, exit 2 (C-13) |
| \`workflow-abandon/usage-no-reason\` | no \`--reason\` | no output, exit 2 |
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

## \`watch/\` (specs 002 y 006)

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
| \`project-snapshot\` | \`watch --format json --once\` | un \`snapshot\` con todas las features del proyecto, exit 0 |
| \`project-empty\` | \`watch --format json --once\` | lo mismo en una carpeta vacía: sin features, exit 0 |
| \`project-approval-live\` | \`watch --format json\` | ejecución en vivo sobre todo el proyecto mientras el script aprobaba \`waiting-review\`, y luego SIGTERM; como \`approval-live\` |

\`--once --feature\` solo se usa para capturar. NEO pasa \`--once\` para todo el proyecto (spec 006).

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

La comprobación de agentes de código, \`agents\` y \`setup-show\` muestran los agentes encontrados en el
\`PATH\` de la terminal que ejecutó el script, así que cambian si cambian ese \`PATH\` o los agentes
instalados.

## spec 005: \`workflow-guide/\`, \`setup-show/\`, \`agents/\`, \`agent-select/\`, \`agent-run/\`, \`workflow-approve/\`, \`workflow-abandon/\`

Estos casos vienen de la spec 005 (research F2–F7 y F10).
- Los casos que necesitan una configuración, o que cambian un proyecto, se ejecutaron en copias del
  proyecto desechable, hechas antes de cualquier cambio.
- Las configuraciones se escribieron con el propio \`setup apply\` de ai-dev, salvo
  \`configuration-invalid\`, cuyo \`.ai-dev/agents.json\` escribió el script a mano en su copia.
- \`$unavailable\` es el primer agente que \`agents\` mostró como no disponible en el Mac de la captura.
- Ningún caso arrancó un agente de código. Todos los casos de \`agent-run\` fallaron antes de lanzar
  nada, y nunca se pasó una instrucción a un agente disponible.

### \`workflow-guide/\` (\`workflow guide --format json -- <id>\`)

| Caso | Contenido |
|---|---|
| \`draft\`, \`specified\`, \`planned\`, \`tasked\`, \`implemented\` | \`step_recommended\` con los roles de serie, \`source\` \`built_in\`, exit 0 |
| \`approved\`, \`abandoned\` | \`workflow_terminal\`, exit 0 |
| \`artifacts-inconsistent\` | \`artifacts_inconsistent\` con \`missing_artifacts\`, exit 1 |
| \`feature-unknown\` | \`feature_unknown\`, exit 1 |
| \`state-invalid\` | \`state_invalid\`, exit 1 |
| \`agent-unavailable\` | \`tasked\` con \`implementation\` asignado a \`$unavailable\`: \`agent_availability\` \`unavailable\`, sin plantilla \`run\`, exit 0 |
| \`configuration-invalid\` | \`tasked\` con una configuración inválida: \`agent_availability\` \`configuration_invalid\`, sin \`agent\`, exit 0 |
| \`usage-whitespace-id\` | id \`" "\`: sin salida, uso en la salida de error, exit 2 |

### \`setup-show/\` (\`setup show --format json\`)

| Caso | Contenido |
|---|---|
| \`not-configured\` | \`not_configured\`, \`source\` \`built_in\`, exit 0 |
| \`configured-warning\` | \`configured\` con \`claude-code\` y \`$unavailable\` elegidos: aviso \`chosen_agent_unavailable:$unavailable\`, exit 0 |
| \`configured\` | \`configured\` con \`claude-code\` y \`codex-cli\` elegidos, sin avisos, exit 0 |
| \`configuration-invalid\` | \`configuration_invalid\` con razones \`{code, value}\`, sin \`source\`, \`roles\` vacío, exit 1 |
| \`usage-extra-argument\` | \`setup show --format json extra\`: sin salida, exit 2 |

### \`agents/\`

| Caso | Contenido |
|---|---|
| \`listing\` | \`agents --format json\`: el catálogo con la disponibilidad de cada agente en el Mac de la captura, exit 0 |
| \`usage-extra-argument\` | \`agents --format json extra\`: sin salida, exit 2 |

### \`agent-select/\` (\`agent select --format json -- <rol>\`)

| Caso | Contenido |
|---|---|
| \`role-selected\` | \`specification\`: \`role_selected\`, exit 0 |
| \`agent-unavailable\` | \`implementation\` asignado a \`$unavailable\`: \`agent_unavailable\` con \`mapped_agent_id\`, exit 1 |
| \`role-unsupported\` | \`Implementation\`: \`role_unsupported\`, exit 1 |
| \`configuration-invalid\` | \`planning\` con una configuración inválida: \`configuration_invalid\`, exit 1 |
| \`usage-whitespace-role\` | rol \`" "\`: sin salida, exit 2 |

### \`agent-run/\` (\`agent run --format json …\`)

| Caso | Argumentos tras \`--format json\` | Contenido |
|---|---|---|
| \`unsupported-agent\` | \`no-such-agent hi\` | \`execution_failed\`, "unsupported agent", exit 1 |
| \`unavailable-agent\` | \`$unavailable hi\` | \`execution_failed\`, "agent unavailable", exit 1 |
| \`missing-instruction\` | \`claude-code\`, entrada estándar vacía | \`execution_failed\`, "instruction required", exit 1 |
| \`usage-no-agent\` | ninguno | sin salida, exit 2 |

### \`workflow-approve/\` y \`workflow-abandon/\`

Cada caso ejecuta \`workflow approve\` o \`workflow abandon\` como \`workflow <verbo> --format json --approver $approver [--reason "$reason"] -- <id> <destino>\`.

| Caso | Argumentos tras las opciones | Contenido |
|---|---|---|
| \`workflow-approve/transition-applied\` | \`approve-implemented approved\`, con razón | \`transition_applied\`, decisión \`approval\`, exit 0 |
| \`workflow-approve/transition-applied-no-reason\` | \`approve-draft specified\` | \`transition_applied\` sin \`reason\`, exit 0 |
| \`workflow-approve/transition-invalid\` | \`approved specified\` | \`transition_invalid\`, exit 1 |
| \`workflow-approve/artifacts-missing\` | \`planned tasked\`, sin \`tasks.md\` | \`artifacts_missing\`, exit 1 |
| \`workflow-approve/target-unsupported\` | \`draft reviewing\` | \`target_unsupported\`, exit 1 |
| \`workflow-approve/feature-unknown\`, \`state-invalid\` | \`<caso> specified\` | ese resultado, exit 1 |
| \`workflow-approve/usage-no-approver\` | sin \`--approver\` | sin salida, exit 2 |
| \`workflow-approve/usage-target-abandoned\` | \`draft abandoned\` | sin salida, exit 2 (C-13 de ai-dev 006) |
| \`workflow-abandon/transition-applied\` | \`abandon-draft abandoned\`, con razón | \`transition_applied\`, decisión \`abandonment\`, exit 0 |
| \`workflow-abandon/transition-invalid\` | \`approved abandoned\` | \`transition_invalid\`, exit 1 |
| \`workflow-abandon/feature-unknown\`, \`state-invalid\` | \`<caso> abandoned\` | ese resultado, exit 1 |
| \`workflow-abandon/usage-wrong-target\` | \`draft planned\` | sin salida, exit 2 (C-13) |
| \`workflow-abandon/usage-no-reason\` | sin \`--reason\` | sin salida, exit 2 |
EOF

# Privacy check (spec 005 SC-004, research F10): no home directory, user name, temporary path, e-mail
# address other than the fixture approver, or key in anything captured.
privacy_fail() {
	die "privacy check: $1 appears in $out; nothing captured may be committed"
}
! grep -rqF -- "$HOME" "$out" || privacy_fail "the home directory"
! grep -rqwF -- "$(id -un)" "$out" || privacy_fail "the user name"
# watch/ is the exception: its events carry the throw-away project's path in `project`, a random
# temporary directory with no personal data (spec 002), which the tests never compare.
# The search is for the directory's own name: ai-dev prints the resolved path, which differs from
# $project ($TMPDIR ends in "/" on macOS, and /var is a link to /private/var).
! grep -rqF --exclude-dir=watch -- "${project##*/}" "$out" || privacy_fail "the throw-away project's path"
! grep -rqF -- "${copies##*/}" "$out" || privacy_fail "the path of the project copies"
! grep -rhoE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+' "$out" | grep -vqxF "$approver" ||
	privacy_fail "an e-mail address other than $approver"
! grep -rqF -- '-----BEGIN' "$out" || privacy_fail "a key"

echo "Captured ai-dev $version into $out"
