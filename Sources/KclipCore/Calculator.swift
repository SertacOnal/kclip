import Foundation

public enum CalculationError: Error, LocalizedError {
    case invalid, limit, divisionByZero, overflow
    public var errorDescription: String? {
        switch self {
        case .invalid: return "Enter a valid expression."
        case .limit: return "The expression is too long or nested too deeply."
        case .divisionByZero: return "Cannot divide by zero."
        case .overflow: return "The result exceeds the supported number range."
        }
    }
}
public enum Calculator {
    public static func evaluate(_ expression: String) throws -> Double {
        guard !expression.isEmpty, expression.utf8.count <= 1024 else { throw CalculationError.limit }
        var parser = Parser(input: Array(expression))
        let result = try parser.expression(depth: 0)
        parser.skipSpaces()
        guard parser.index == parser.input.count else { throw CalculationError.invalid }
        return try parser.finite(result)
    }
    public static func formatted(_ value: Double) -> String { String(format: "%.12g", locale: Locale(identifier: "en_US_POSIX"), value == 0 ? 0 : value) }
    private struct Parser {
        let input: [Character]
        var index = 0
        mutating func skipSpaces() { while index < input.count && input[index].isWhitespace { index += 1 } }
        mutating func take(_ c: Character) -> Bool {
            skipSpaces()
            if index < input.count && input[index] == c { index += 1; return true }
            return false
        }
        func finite(_ n: Double) throws -> Double { guard n.isFinite else { throw CalculationError.overflow }; return n }
        mutating func expression(depth: Int) throws -> Double {
            guard depth < 32 else { throw CalculationError.limit }
            var n = try term(depth: depth)
            while true {
                if take("+") { n = try finite(n + term(depth: depth)) }
                else if take("-") { n = try finite(n - term(depth: depth)) }
                else { return n }
            }
        }
        mutating func term(depth: Int) throws -> Double {
            var n = try factor(depth: depth)
            while true {
                if take("*") { n = try finite(n * factor(depth: depth)) }
                else if take("/") {
                    let divisor = try factor(depth: depth)
                    guard divisor != 0 else { throw CalculationError.divisionByZero }
                    n = try finite(n / divisor)
                } else { return n }
            }
        }
        mutating func factor(depth: Int) throws -> Double {
            guard depth < 32 else { throw CalculationError.limit }
            if take("+") { return try factor(depth: depth + 1) }
            if take("-") { return try -factor(depth: depth + 1) }
            var n: Double
            if take("(") {
                n = try expression(depth: depth + 1)
                guard take(")") else { throw CalculationError.invalid }
            } else {
                skipSpaces()
                let start = index
                var separator = false
                var digit = false
                while index < input.count {
                    let c = input[index]
                    if c >= "0" && c <= "9" { digit = true; index += 1 }
                    else if c == "." || c == "," {
                        guard !separator else { throw CalculationError.invalid }
                        separator = true; index += 1
                    } else { break }
                }
                guard digit, let number = Double(String(input[start..<index]).replacingOccurrences(of: ",", with: ".")) else { throw CalculationError.invalid }
                n = try finite(number)
            }
            if take("%") { n /= 100 }
            return n
        }
    }
}
