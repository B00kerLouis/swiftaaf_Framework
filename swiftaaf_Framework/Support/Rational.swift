import Foundation

public struct AAFRational: Hashable, Comparable, CustomStringConvertible, ExpressibleByIntegerLiteral {
    public var numerator: Int64
    public var denominator: Int64

    public init(integerLiteral value: Int64) {
        self.init(value, 1)
    }

    public init(_ numerator: Int64 = 0, _ denominator: Int64 = 1) {
        if denominator == 0 {
            if numerator == 0 {
                self.numerator = 0
                self.denominator = 1
            } else {
                preconditionFailure("Fraction(\(numerator), 0)")
            }
        } else {
            self.numerator = numerator
            self.denominator = denominator
        }
    }

    public init(_ value: Double) {
        let limited = AAFRational.limitDenominator(value, maxDenominator: 0x7fff_ffff)
        self.numerator = limited.numerator
        self.denominator = limited.denominator
    }

    public init(_ string: String) throws {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if let slash = trimmed.firstIndex(of: "/") {
            let left = String(trimmed[..<slash]).trimmingCharacters(in: .whitespaces)
            let right = String(trimmed[trimmed.index(after: slash)...]).trimmingCharacters(in: .whitespaces)
            guard let numerator = Int64(left), let denominator = Int64(right) else {
                throw AAFError.invalidValue("Invalid literal for Fraction: \(string)")
            }
            self.init(numerator, denominator)
            return
        }

        guard let decimal = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")) else {
            throw AAFError.invalidValue("Invalid literal for Fraction: \(string)")
        }
        self = AAFRational(decimal)
    }

    public init(_ decimal: Decimal) {
        var value = decimal
        var exponent = 0
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 18, .plain)
        value = rounded

        while !value.isWholeNumber && exponent < 18 {
            value *= 10
            exponent += 1
        }

        let numerator = NSDecimalNumber(decimal: value).int64Value
        let denominator = Int64(pow(10.0, Double(exponent)))
        self.init(numerator, denominator)
    }

    public var doubleValue: Double {
        Double(numerator) / Double(denominator)
    }

    public var description: String {
        denominator == 1 ? "\(numerator)" : "\(numerator)/\(denominator)"
    }

    public static func < (lhs: AAFRational, rhs: AAFRational) -> Bool {
        lhs.doubleValue < rhs.doubleValue
    }

    public static func + (lhs: AAFRational, rhs: AAFRational) -> AAFRational {
        AAFRational(lhs.numerator * rhs.denominator + rhs.numerator * lhs.denominator,
                    lhs.denominator * rhs.denominator)
    }

    public static func - (lhs: AAFRational, rhs: AAFRational) -> AAFRational {
        AAFRational(lhs.numerator * rhs.denominator - rhs.numerator * lhs.denominator,
                    lhs.denominator * rhs.denominator)
    }

    public static func * (lhs: AAFRational, rhs: AAFRational) -> AAFRational {
        AAFRational(lhs.numerator * rhs.numerator, lhs.denominator * rhs.denominator)
    }

    public static func / (lhs: AAFRational, rhs: AAFRational) -> AAFRational {
        AAFRational(lhs.numerator * rhs.denominator, lhs.denominator * rhs.numerator)
    }

    private static func limitDenominator(_ value: Double, maxDenominator: Int64) -> AAFRational {
        if value.isNaN || value.isInfinite {
            return AAFRational(0, 1)
        }

        let sign: Int64 = value < 0 ? -1 : 1
        var x = abs(value)
        var previousNumerator: Int64 = 0
        var numerator: Int64 = 1
        var previousDenominator: Int64 = 1
        var denominator: Int64 = 0

        while true {
            let a = Int64(floor(x))
            let nextNumerator = a * numerator + previousNumerator
            let nextDenominator = a * denominator + previousDenominator
            if nextDenominator > maxDenominator {
                break
            }

            previousNumerator = numerator
            numerator = nextNumerator
            previousDenominator = denominator
            denominator = nextDenominator

            let remainder = x - Double(a)
            if remainder < Double.ulpOfOne {
                break
            }
            x = 1.0 / remainder
        }

        if denominator == 0 {
            denominator = 1
        }

        var signedNumerator = numerator * sign
        if signedNumerator > 0x7fff_ffff {
            signedNumerator = 0x7fff_ffff
        } else if signedNumerator < -0x7fff_ffff {
            signedNumerator = -0x7fff_ffff
        }

        return AAFRational(signedNumerator, denominator)
    }
}

private extension Decimal {
    var isWholeNumber: Bool {
        var value = self
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .plain)
        return rounded == self
    }
}
