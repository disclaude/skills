// A list the app only reads: an entry it cannot decode, such as one of a kind a newer backend added, is left out
// instead of failing the whole answer. A list the app writes back stays a plain array, so a save cannot drop an entry.
@propertyWrapper
public struct LossyList<Element> {
    public var wrappedValue: [Element]
    // How many entries were left out, so that the reader of the route can log it: answer.$orders.
    public private(set) var projectedValue = 0

    public init(wrappedValue: [Element]) {
        self.wrappedValue = wrappedValue
    }
}

extension LossyList: Decodable where Element: Decodable {
    // Never throws, so that JSONDecoder moves on past an entry that does not read.
    private struct Entry: Decodable {
        let value: Element?

        init(from decoder: any Decoder) throws {
            value = try? Element(from: decoder)
        }
    }

    public init(from decoder: any Decoder) throws {
        let entries = try [Entry](from: decoder)
        wrappedValue = entries.compactMap(\.value)
        projectedValue = entries.count - wrappedValue.count
    }
}

extension LossyList: Equatable where Element: Equatable {}
extension LossyList: Sendable where Element: Sendable {}

// A value of a newer backend reads as the fallback its type names, so that the part it stands in still reads.
public protocol FallbackValue: RawRepresentable<String>, Decodable, Equatable, Sendable {
    static var fallback: Self { get }
}

extension FallbackValue {
    public init(from decoder: any Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .fallback
    }
}
