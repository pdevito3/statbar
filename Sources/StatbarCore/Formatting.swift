/// Text for the menu bar and the popover. It does not use Foundation formatters, because they load the ICU data.
public enum Format {
    /// Rounds a fraction to a whole percent from 0 to 100.
    public static func percent(_ fraction: Double) -> String {
        "\(wholePercent(fraction))%"
    }

    public static func wholePercent(_ fraction: Double) -> Int {
        guard fraction.isFinite else { return 0 }
        return Int((min(max(fraction, 0), 1) * 100).rounded())
    }

    /// A process load, where 100% is one core.
    public static func processPercent(_ percent: Double) -> String {
        oneDecimal(percent) + "%"
    }

    /// Memory, in units of 1024, as Activity Monitor shows it.
    public static func memory(_ bytes: UInt64) -> String {
        scaled(bytes, step: 1024)
    }

    /// Storage, in units of 1000, as Finder shows it.
    public static func storage(_ bytes: UInt64) -> String {
        scaled(bytes, step: 1000)
    }

    public static func count(_ value: Int, _ singular: String, _ plural: String) -> String {
        "\(grouped(value)) \(value == 1 ? singular : plural)"
    }

    static func grouped(_ value: Int) -> String {
        var digits = String(value.magnitude)
        var groups: [Substring] = []
        while digits.count > 3 {
            groups.insert(digits.suffix(3), at: 0)
            digits.removeLast(3)
        }
        groups.insert(digits[...], at: 0)
        return (value < 0 ? "-" : "") + groups.joined(separator: ",")
    }

    private static func scaled(_ bytes: UInt64, step: Double) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB", "PB"]
        var value = Double(bytes)
        var unit = 0
        // 999.5 rounds to 1000, so go to the next unit before the text gets there.
        while value >= step - 0.5, unit < units.count - 1 {
            value /= step
            unit += 1
        }
        let decimals = unit > 0 && value < 99.95
        return (decimals ? oneDecimal(value) : String(Int(value.rounded()))) + " " + units[unit]
    }

    private static func oneDecimal(_ value: Double) -> String {
        let tenths = Int((value * 10).rounded())
        return "\(tenths / 10).\(tenths % 10)"
    }
}
