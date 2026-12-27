import Foundation
import ShopContent
import ShopModel
import ShopTestSupport
import Synchronization
import Testing

// Stands in for the backend and behaves like it: the last answer given that fits counts. `after` names a request that
// must have come before, `version` the one the body must carry. A held key waits until the test lets it go. Answers come
// from the examples of the contract by name, and a request nobody prepared fails the test.
final class TransportDouble: HttpTransport {
    private struct State {
        var answers: [Answer] = []
        var held: Set<String> = []
        var waiting: [String: [CheckedContinuation<Void, Never>]] = [:]
        var asked: [String: Int] = [:]
    }

    private struct Answer {
        let key: String
        let after: String?
        let version: Int?
        let response: HttpResponse
    }

    private struct Versioned: Decodable {
        let version: Int
    }

    private let state = Mutex(State())

    @discardableResult
    func given(
        _ key: String,
        _ name: String,
        status: Int = 200,
        after: String? = nil,
        version: Int? = nil
    ) throws -> Self {
        let body = try example(name)
        let answer = Answer(
            key: key,
            after: after,
            version: version,
            response: .answered(status: status, body: body)
        )
        state.withLock { $0.answers.append(answer) }
        return self
    }

    @discardableResult
    func givenNoConnection(_ key: String) -> Self {
        let answer = Answer(
            key: key,
            after: nil,
            version: nil,
            response: .noConnection
        )
        state.withLock { $0.answers.append(answer) }
        return self
    }

    // Only the next request waits, and it gets what was given when it came in.
    @discardableResult
    func givenHeld(_ key: String) -> Self {
        _ = state.withLock { $0.held.insert(key) }
        return self
    }

    func release(_ key: String) {
        let waiting = state.withLock { state in
            state.held.remove(key)
            return state.waiting.removeValue(forKey: key) ?? []
        }
        for continuation in waiting { continuation.resume() }
    }

    func untilAsked(_ key: String, times: Int = 1) async throws {
        try await until("\(times) x \(key)") { self.state.withLock { $0.asked[key, default: 0] } >= times }
    }

    func send(_ request: HttpRequest) async -> HttpResponse {
        let key = key(request)
        let version = request.body.flatMap { try? JSONDecoder().decode(Versioned.self, from: $0) }?.version
        let answer = state.withLock { state in
            let fitting = state.answers.last { answer in
                answer.key == key
                    && (answer.after.map { state.asked[$0] != nil } ?? true)
                    && (answer.version.map { $0 == version } ?? true)
            }
            state.asked[key, default: 0] += 1
            return fitting?.response
        }
        if answer == nil { Issue.record("no answer prepared for \(key)") }
        await withCheckedContinuation { continuation in
            let goesOn = state.withLock { state in
                guard state.held.remove(key) != nil else { return true }
                state.waiting[key, default: []].append(continuation)
                return false
            }
            if goesOn { continuation.resume() }
        }
        return answer ?? .noConnection
    }
}

private func key(_ request: HttpRequest) -> String { "\(request.method) \(request.path)" }

extension OrdersPageContent {
    var filled: FilledOrders? {
        guard case .filled(let orders) = state else { return nil }
        return orders
    }

    var titles: [String] { filled?.rows.map(\.title) ?? [] }
}
