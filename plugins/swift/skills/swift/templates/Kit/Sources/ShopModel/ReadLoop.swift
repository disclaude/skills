// The next wait starts when a read has ended. A read answers nil once its model is gone, so the loop holds the model
// only while it reads, never across the wait, and ends with it.
@MainActor
func readRepeatedly(
    every interval: Duration,
    sleep: @Sendable (Duration) async throws -> Void,
    read: () async -> Void?
) async {
    while !Task.isCancelled, await read() != nil {
        do {
            try await sleep(interval)
        } catch {
            return
        }
    }
}
