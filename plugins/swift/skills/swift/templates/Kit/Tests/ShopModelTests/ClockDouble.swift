import Foundation
import Synchronization

// Time passes only while the model waits. After the given number of waits its task ends.
final class ClockDouble: Sendable {
    private struct State {
        var now: Date
        var waits: Int
    }

    private let state: Mutex<State>

    init(at now: Date, waits: Int) {
        state = Mutex(State(now: now, waits: waits))
    }

    var now: Date { state.withLock { $0.now } }

    func sleep(_ duration: Duration) throws {
        try state.withLock { state in
            guard state.waits > 0 else { throw CancellationError() }
            state.waits -= 1
            state.now += Double(duration.components.seconds)
        }
    }
}
