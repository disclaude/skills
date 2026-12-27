// What a model keeps of its reads: at most `limit` entries, and the one used least recently goes first when a new one
// would pass the limit. Setting an entry and `use` count as a use.
public struct Recent<Key: Hashable, Value> {
    public let limit: Int
    private var values: [Key: Value] = [:]
    // Least recently used first.
    private var order: [Key] = []

    public init(limit: Int) {
        self.limit = limit
    }

    public var count: Int {
        values.count
    }

    // Reading through the subscript does not count as a use, so that a view drawing the model never writes to it.
    public subscript(key: Key) -> Value? {
        get {
            values[key]
        }
        set {
            order.removeAll { $0 == key }
            values[key] = newValue
            guard newValue != nil else {
                return
            }
            order.append(key)
            if order.count > limit {
                values[order.removeFirst()] = nil
            }
        }
    }

    @discardableResult
    public mutating func use(_ key: Key) -> Value? {
        guard let value = values[key] else {
            return nil
        }
        order.removeAll { $0 == key }
        order.append(key)
        return value
    }

    public mutating func removeAll(where drop: (Key, Value) -> Bool) {
        values = values.filter { !drop($0.key, $0.value) }
        order.removeAll { values[$0] == nil }
    }
}

extension Recent: Sendable where Key: Sendable, Value: Sendable {}
