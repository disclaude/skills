import Synchronization

// Far above what a wait takes on a slow runner and far below the time limit of a test.
let waitLimit: Duration = .seconds(10)

struct WaitTimedOut: Error, CustomStringConvertible {
    let what: String

    var description: String {
        "gave up waiting for \(what) after \(waitLimit)"
    }
}

// Runs the operation in a task of its own and stops waiting for it at the limit. The time limit of a test
// cancels it but then waits for it to return, so a wait that ignores cancellation would hold the run forever.
public func bounded<T: Sendable>(
    _ what: String,
    _ operation: @escaping @Sendable () async throws -> T
) async throws -> T {
    let outcome = Outcome<T>()
    let work = Task {
        do {
            outcome.finish(.success(try await operation()))
        } catch {
            outcome.finish(.failure(error))
        }
    }
    let limit = Task {
        do {
            try await Task.sleep(for: waitLimit)
        } catch {
            return
        }
        outcome.finish(.failure(WaitTimedOut(what: what)))
    }
    defer {
        limit.cancel()
        work.cancel()
    }
    return try await withTaskCancellationHandler {
        try await outcome.value()
    } onCancel: {
        outcome.finish(.failure(CancellationError()))
    }
}

extension Task where Success: Sendable, Failure == Never {
    public func value(within what: String) async throws -> Success {
        try await bounded(what) { await self.value }
    }
}

extension Task where Success: Sendable, Failure == any Error {
    public func value(within what: String) async throws -> Success {
        try await bounded(what) { try await self.value }
    }
}

// Waits for an event and looks again after each turn of the main loop.
@MainActor
public func until(_ what: String, _ isTrue: @escaping @MainActor @Sendable () -> Bool) async throws {
    try await bounded(what) {
        while await !isTrue() {
            try Task.checkCancellation()
            await Task.yield()
        }
    }
}

// The first result counts; a later one, such as the work finishing after the limit, is dropped.
private final class Outcome<T: Sendable>: Sendable {
    private struct State {
        var result: Result<T, any Error>?
        var waiter: CheckedContinuation<T, any Error>?
    }

    private let state = Mutex(State())

    func finish(_ result: Result<T, any Error>) {
        let waiter = state.withLock { state -> CheckedContinuation<T, any Error>? in
            guard state.result == nil else {
                return nil
            }
            state.result = result
            defer { state.waiter = nil }
            return state.waiter
        }
        waiter?.resume(with: result)
    }

    func value() async throws -> T {
        try await withCheckedThrowingContinuation { waiter in
            let result = state.withLock { state -> Result<T, any Error>? in
                if state.result == nil {
                    state.waiter = waiter
                }
                return state.result
            }
            if let result {
                waiter.resume(with: result)
            }
        }
    }
}
