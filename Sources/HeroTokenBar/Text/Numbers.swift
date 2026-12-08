import Foundation

/// How the game writes its numbers: short, whatever their size, since the descent never ends.
enum Numbers {
    private static let english = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
    /// Past the million, French counts in milliards and billions.
    private static let french = ["", "K", "M", "Md", "Bn", "Bd", "Tn", "Td", "Qa", "Qd", "Qi", "Qq"]

    /// 950, 1.2K, 34K, 5.6M, then powers of ten once the suffixes run out.
    static func short(_ value: Double) -> String {
        guard value.isFinite else { return "∞" }
        let negative = value < 0
        var scaled = abs(value)
        if scaled < 1000 { return (negative ? "-" : "") + String(Int(scaled.rounded(.down))) }
        let suffixes = Lang.current == .fr ? french : english
        var index = 0
        while scaled >= 1000, index < suffixes.count - 1 {
            scaled /= 1000
            index += 1
        }
        if scaled >= 1000 {
            let exponent = Int(log10(abs(value)).rounded(.down))
            let mantissa = abs(value) / pow(10, Double(exponent))
            return (negative ? "-" : "") + decimal(mantissa, 2) + "e\(exponent)"
        }
        let body = scaled < 10 ? decimal(floor(scaled * 100) / 100, 2)
            : scaled < 100 ? decimal(floor(scaled * 10) / 10, 1) : String(Int(scaled))
        return (negative ? "-" : "") + body + suffixes[index]
    }

    static func short(_ value: Int) -> String { short(Double(value)) }

    /// At most `digits` decimals, none when they are zeros, with the language's separator.
    static func decimal(_ value: Double, _ digits: Int) -> String {
        var text = String(format: "%.\(digits)f", value)
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        return Lang.current == .fr ? text.replacingOccurrences(of: ".", with: ",") : text
    }

    /// "12%", "12.5%": a share already in percent.
    static func percent(_ value: Double, digits: Int = 0) -> String {
        decimal(value, digits) + (Lang.current == .fr ? "\u{202F}%" : "%")
    }

    /// "+12%" or "-8%".
    static func signedPercent(_ value: Double, digits: Int = 1) -> String {
        (value < 0 ? "-" : "+") + percent(abs(value), digits: digits)
    }

    /// "6 s", never cut between two lines.
    static func seconds(_ value: Double) -> String { decimal(value, 1) + "\u{00A0}s" }

    /// Every digit, grouped.
    static func full(_ value: Int) -> String {
        value.formatted(.number.locale(Lang.current.locale))
    }

    /// "45 s", "12 min", "3 h 20", "2 d 4 h".
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        if total < 60 { return "\(total) s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        if hours < 24 {
            let rest = minutes % 60
            return rest == 0 ? "\(hours) h" : "\(hours) h \(String(format: "%02d", rest))"
        }
        let days = hours / 24, left = hours % 24
        let unit = Lang.current == .fr ? "j" : "d"
        return left == 0 ? "\(days) \(unit)" : "\(days) \(unit) \(left) h"
    }
}
