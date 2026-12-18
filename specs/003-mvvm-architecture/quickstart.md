# Quickstart: Validating Spec 003 (MVVM, no visible change)

This guide shows that the refactor kept NEO identical for its users and that the architecture rules hold.
Record every result in `specs/003-mvvm-architecture/evidence.md`.

## Prerequisites

- Xcode 27.2 (the same as CI) and macOS 14 or later.
- ai-dev v0.4.0 or later in `~/.local/bin/ai-dev`, the sample project of spec 001's quickstart, and the
  MacBook Pro M1 Pro used for ANP-10.
- A v0.1.0 build to compare with, either the release zip or a build of tag `v0.1.0`.

## 1. Automated gates (G1–G8)

```bash
scripts/ci-gates.sh
```

**Expected:** every gate passes, including **G8 Architecture rules**. G8 prints its self-test cases
and then `G8 architecture rules: OK`.

Each gate can also be run by itself:

```bash
scripts/test-architecture-gate.sh
```

```bash
scripts/check-architecture.sh
```

## 2. Prove G8 catches a violation by hand (FR-021)

1. Add `import AIDevClient` to any file in `macos/NEO/Views/`.
2. Run `scripts/check-architecture.sh`.
3. **Expected:** exit 1, with `G8 FAIL: macos/NEO/Views/<file>:<line>: A3 a view imports AIDevClient (ADR-007)`.
4. Revert the line, and check with `git diff --stat` that the tree is clean again.

## 3. Test inventory (FR-003)

Run the app tests:

```bash
xcodebuild -project macos/NEO.xcodeproj -scheme NEO -destination 'platform=macOS' test
```

**Expected:**
- every test listed as *kept* or *adapted* in `plan.md` (*Test inventory*) passes;
- every *moved* test exists under its new name;
- the new `NEOViewModelTests` and `MenuViewModelTests` pass.

## 4. Visible behavior vs v0.1.0 (SC-001, SC-007)

Repeat these checks on the new build, with v0.1.0 at hand to compare:

- **Spec 001:** M1, M2, M3, M4, M5, M7, M8 and M9.
- **Spec 002:** M10, M12, M13, M14, M15 and M17.

**Expected:**
- the same faces, positions, menu items, order, texts (English and Spanish), dialogs, focus behavior,
  VoiceOver label and value, and timings as v0.1.0;
- no second NEO;
- no `ai-dev watch` left after quitting.

Note any difference, however small, as a failure.

## 5. Idle use (FR-004, SC-003)

1. Start the new build, with live updates on and the sample project selected, and leave it alone.
2. Run:

   ```bash
   scripts/measure-idle.sh specs/003-mvvm-architecture/evidence/idle
   ```

3. **Expected:** `summary.txt` shows average CPU below 1 % and memory below 150 MB. Record it next to
   v0.1.0's 0.027 % CPU and 24.5 MB.
