import Foundation

/// Short, idle-game style numbers: 950, 12.3K, 4.56M ... Dc, then aa, ab, ac ...
public enum Format {
    static let suffixes = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]

    public static func number(_ value: Double) -> String {
        guard value.isFinite else { return "∞" }
        let n = Swift.max(0, value)
        if n < 1000 {
            if n < 10 && n.rounded(.down) != n { return String(format: "%.1f", n) }
            return String(Int(n.rounded(.down)))
        }
        var group = Int((log10(n) / 3).rounded(.down))
        var mantissa = n / pow(10, Double(3 * group))
        if mantissa >= 999.5 {
            mantissa /= 1000
            group += 1
        }
        let digits = mantissa < 9.995 ? 2 : (mantissa < 99.95 ? 1 : 0)
        return String(format: "%.\(digits)f", mantissa) + suffix(group)
    }

    static func suffix(_ group: Int) -> String {
        if group < suffixes.count { return suffixes[group] }
        let k = group - suffixes.count
        let first = Character(UnicodeScalar(UInt8(97 + (k / 26) % 26)))
        let second = Character(UnicodeScalar(UInt8(97 + k % 26)))
        return String(first) + String(second)
    }

    /// 4.2s, 42s, 3m 20s, 2h 5m
    public static func duration(_ seconds: Double) -> String {
        let s = Swift.max(0, seconds)
        if s < 10 { return String(format: "%.1fs", s) }
        if s < 60 { return "\(Int(s.rounded(.up)))s" }
        let whole = Int(s)
        if s < 3600 { return "\(whole / 60)m \(whole % 60)s" }
        return "\(whole / 3600)h \(whole % 3600 / 60)m"
    }

    /// "+12%" style label for a fraction like 0.12.
    public static func percent(_ fraction: Double) -> String {
        // Round off floating-point noise first, so 0.58 shows as 58% and not 57%.
        "+" + number((fraction * 1e8).rounded() / 1e6) + "%"
    }
}
