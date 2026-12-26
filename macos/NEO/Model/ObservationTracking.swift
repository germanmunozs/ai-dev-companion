import Observation

/// A running `observeChanges(_:read:onChange:)`; `cancel()` stops it.
@MainActor
final class ObservationLoop {
  private(set) var isCancelled = false

  func cancel() { isCancelled = true }
}

/// Calls `onChange` on the main actor with the new value each time something `read` uses changes
/// (spec 003 research M2). It registers again after each change, and stops when `owner` is released
/// or the loop is cancelled. Changes within one main-actor turn arrive as one call. Not named `observe`,
/// which AppKit types already have (key-value observing).
@MainActor
@discardableResult
func observeChanges<Owner: AnyObject & Sendable, Value>(
  _ owner: Owner, read: @escaping @MainActor (Owner) -> Value,
  onChange: @escaping @MainActor (Owner, Value) -> Void
) -> ObservationLoop {
  let loop = ObservationLoop()
  track(owner, read: read, onChange: onChange, loop: loop)
  return loop
}

@MainActor
private func track<Owner: AnyObject & Sendable, Value>(
  _ owner: Owner, read: @escaping @MainActor (Owner) -> Value,
  onChange: @escaping @MainActor (Owner, Value) -> Void, loop: ObservationLoop
) {
  guard !loop.isCancelled else { return }
  withObservationTracking {
    _ = read(owner)
  } onChange: { [weak owner] in
    Task { @MainActor in
      guard let owner, !loop.isCancelled else { return }
      onChange(owner, read(owner))
      track(owner, read: read, onChange: onChange, loop: loop)
    }
  }
}
