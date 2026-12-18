/// A system event the Model or a ViewModel reacts to (spec 003 research M4). An AppKit adapter in
/// `Views/` produces them, so nothing here imports AppKit.
enum SystemEvent: Sendable {
  /// The Mac woke up.
  case wake
  /// A display was connected, disconnected or rearranged, or its resolution or scaling changed.
  case screensChanged
}

/// Where system events come from.
protocol SystemEventSource: Sendable {
  /// A new stream for each caller, with every event from the call on.
  func events() -> AsyncStream<SystemEvent>
}
