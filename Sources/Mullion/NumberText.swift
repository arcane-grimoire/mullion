import Foundation

/// How a number field's text and a script's number meet. They are compared as numbers, so a field keeps "1." or "1.50"
/// while that is what's being typed.
public enum NumberText {
    /// The number the text says, if it says one yet.
    public static func parse(_ text: String) -> Double? {
        guard text.wholeMatch(of: /-?([0-9]+(\.[0-9]*)?|\.[0-9]+)/) != nil, let number = Double(text), number.isFinite
        else { return nil }
        return number
    }

    /// Whether the text could go on to be a number: nothing else can be typed.
    public static func allows(_ text: String) -> Bool { text.wholeMatch(of: /-?[0-9]*(\.[0-9]*)?/) != nil }

    /// Allowed, but not a number yet: "", "-", ".".
    public static func isUnfinished(_ text: String) -> Bool { allows(text) && parse(text) == nil }

    public static func format(_ number: Double?) -> String {
        guard let number, number.isFinite else { return "" }
        if number == number.rounded() && abs(number) < 1e15 { return String(Int(number)) }
        let short = String(number)
        guard let e = short.firstIndex(of: "e"), let exponent = Int(short[short.index(after: e)...]) else { return short }
        // A field can't hold "1e-05", so the point is moved by hand, keeping the same digits.
        let mantissa = short[..<e].drop { $0 == "-" }
        let parts = mantissa.split(separator: ".")
        let digits = parts.joined()
        let point = parts[0].count + exponent
        let plain = point <= 0 ? "0." + String(repeating: "0", count: -point) + digits
            : point >= digits.count ? digits + String(repeating: "0", count: point - digits.count)
            : digits.prefix(point) + "." + digits.dropFirst(point)
        return (number < 0 ? "-" : "") + plain
    }
}
