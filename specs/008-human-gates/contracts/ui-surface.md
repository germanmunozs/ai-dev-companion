# UI Contract: Approve and Abandon (macOS)

Text in English; the Spanish text is beside it in the String Catalog. `State` is NEO's name with ai-dev's token, as in
spec 006, for example "Planned (planned)". Project text is always plain.

## The panel, Now tab

Two rows directly after the status, so they do not move when the guide arrives:

| Heading | Text | Button |
|---|---|---|
| Next step for you | `<feature>`: `State` → `State` | Approve… / Aprobar… |
| Stop this feature | `<feature>`: `State` → Abandoned (abandoned) | Abandon… / Abandonar… |

Neither exists when there is no chosen feature, its state cannot be read, or it is final. The highlight still starts on
the status, so opening the panel and pressing Return does nothing.

## Decision dialog

1. **Title**: "Approve this step?" or "Abandon this feature?"
2. **Facts**: project (name and path), feature, `State` → `State`.
3. **Approver**: text field; below it, "From git", "Saved for this project" or "Type who approves"; when the
   user changed it, "Confirm saves it for this project".
4. **Reason**: text field, "optional" or "required".
5. **Command**: monospaced, wrapped, selectable, complete. It scrolls when it is long. While something is missing it
   shows what: "Type a reason to see the command."
6. **Notice**: "ai-dev will write the approver and the reason in this project. It does not verify who you are." For
   Abandon also: "This cannot be undone."
7. **Buttons**: Cancel (Escape) and Confirm (⌘Return). When Confirm is not available, the reason is written beside it.

| Why Confirm is not available | Text |
|---|---|
| No approver / no reason | Type the approver. / Type the reason. |
| The state changed | This feature is now `State`. Close this and decide again. |
| It cannot be read | NEO cannot read this feature now. |
| NEO does not know which ai-dev to use | NEO does not know which ai-dev to use. |

## Result

| Verdict | Title | Below |
|---|---|---|
| applied | Applied | `State` → `State`, as ai-dev reports them |
| not applied | Not applied | ai-dev's outcome with NEO's name for it, `State` → `State` if ai-dev reports them, and "Missing artifact: …", one per line |
| unknown | Result unknown | "ai-dev did not give a clear answer. The decision may or may not have been recorded." |
| not run | Not run | "ai-dev could not be started. Nothing was changed." |

Then, always: "State now: `State`", or "Reading…", or why it cannot be read. It stays current until Close. ai-dev's warnings go last, verbatim, under
"ai-dev says". Each verdict has a symbol and a text. The screen reader announces it. The only button is Close, which
Return and Escape press. There is no button to repeat. After Close, the panel is there again.

## Menu

"Approver…" / "Aprobador…", after "Feature…". Not available without a project. Its dialog: the project, a text field, where
the value comes from, "Use Git's Value" (only with a saved one), Cancel (Escape) and Save (Return). "Use Git's Value" shows
it, or "Git has no value for this project"; only Save forgets the saved one. When the user changed it: "Save keeps it for
this project". It closes when another project is chosen.

## Preferences

`approver.byProject` (dictionary, project path → approver).
