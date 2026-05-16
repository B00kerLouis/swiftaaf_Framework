import Foundation

public enum AAFError: Error, Equatable, LocalizedError {
    case attach(String)
    case property(String)
    case compoundFileBinary(String)
    case invalidValue(String)
    case endOfData(expected: Int, actual: Int)

    public var errorDescription: String? {
        switch self {
        case let .attach(message):
            return message
        case let .property(message):
            return message
        case let .compoundFileBinary(message):
            return message
        case let .invalidValue(message):
            return message
        case let .endOfData(expected, actual):
            return "expected \(expected) bytes, got \(actual)"
        }
    }
}
