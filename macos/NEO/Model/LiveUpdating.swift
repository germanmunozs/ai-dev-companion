import AIDevClient
import NEOCore

/// The live updater as the refresher sees it (spec 002 plan, principle VI): one small seam so app
/// tests drive the refresher without processes.
protocol LiveUpdating: Sendable {
  var updates: AsyncStream<LiveUpdate> { get }
  func setProject(_ path: String?) async
  func aiDevChanged() async
  func retryNow() async
  func stop() async
}

extension LiveUpdater: LiveUpdating {}
