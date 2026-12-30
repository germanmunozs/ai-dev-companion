# Data Model: Approve and Abandon from the Panel (macOS)

## NEOCore (pure)

### `WorkflowState.next`

The state that follows, or nothing: `draft` → `specified` → `planned` → `tasked` → `implemented` → `approved`.

### `GateCommand`

| Field | Meaning |
|---|---|
| `executable` | Absolute path of ai-dev. |
| `request` | Spec 005's `GateRequest`: verb, feature, target, approver, reason. |
| `arguments` | Derived; the exact list of research H3. |
| `display` | Derived; one text with every argument, quoted, with invisible characters written as codes. |

It cannot be built with an approver that is missing, or without a reason to abandon. Approver and reason are cleaned by
`GateText.clean` (one line, trimmed); a result that is empty counts as missing.

### `GateRun`

What is known after a run: `result` (spec 005's `GateResult`, extended with *not run*) and `warnings`, ai-dev's standard
error. Its verdict:

| Result | Verdict |
|---|---|
| Report with `transition_applied` | applied |
| Any other report | not applied, with the outcome |
| Exit code 2, unreadable, no answer in time, too much output, a signal | unknown |
| The process did not start | not run |

### `ApprovalLog`

The last recorded approval and its instant. An approval of the same feature within 60 s of the previous one is ignored
(H6). Another feature, or a later one, replaces it. A change of project empties it.

## AIDevClient

- **`AIDevClient.run(GateCommand, project)`** → `GateRun`. It runs the command as given, once.
- **`GitIdentity.email(project)`** → text or nothing (H7).

## App: Model

### `ApproverSettings` (preferences)

`approver.byProject`: project path → approver. An empty or missing value means none.

### `ApproverSource`

`approver(for project)` → value and origin: `saved`, `git` or `none`. It asks git only when nothing is saved.

### `DecisionService`

Runs a `GateCommand`, reports an approval that reached `approved` to `StatusRefresher`, and waits for a newer reading (H5).

## App: ViewModels

### `DecisionViewModel`

| Phase | Shown | Leaves when |
|---|---|---|
| `closed` | nothing | the panel's Approve or Abandon |
| `editing` | the decision, approver, reason, command | Confirm, Cancel, or another project or feature is chosen |
| `running` | the command and "Running…"; it cannot be closed | the command ends (10 s at most, plus the end of the process) |
| `finished` | the result, ai-dev's warnings, the current state once a newer reading arrives | Close |

- The decision's project, feature and origin state are fixed when it opens.
- `canConfirm` is true only in `editing`, with a valid `GateCommand`, a known ai-dev, and while the current observation is
  readable and has that feature in that same state. Otherwise `blockedReason` says why.
- A state that changes back makes Confirm available again: the dialog is again true.
- git's answer fills the approver only if the user has not typed in it.
- Without live updates, opening asks for a reading at once, so the state shown is not up to 30 s old.

### `ApproverViewModel`

The menu's dialog: the project, the approver, where it comes from, *Save* and *Use git's value*. Without a project the
menu item is not available.

### `PanelViewModel`, `PanelRows`

- New action `decide(verb, feature, state)`, only in Now, only for the chosen feature with a readable, non-final state.
- The flag "a dialog is open" becomes a count (H1).
