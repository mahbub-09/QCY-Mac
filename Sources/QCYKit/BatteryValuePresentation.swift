/// Presentation for the N20 Pro's first two verified item 2F battery fields.
/// A raw zero is deliberately not presented as 0% until zero/unavailable semantics are verified.
public enum BatteryValuePresentation {
    public static func tile(_ raw: UInt8?) -> String {
        guard let raw else { return "Unavailable" }
        guard raw > 0, raw <= 100 else { return "\(raw) raw" }
        return "\(raw)%"
    }

    public static func menuBar(_ values: [UInt8]?, isFresh: Bool = true) -> String? {
        guard isFresh else { return "L —  R —" }
        guard let values, values.count >= 2 else { return nil }
        return "L \(menuBarValue(values[0]))  R \(menuBarValue(values[1]))"
    }

    private static func menuBarValue(_ raw: UInt8) -> String {
        guard raw > 0, raw <= 100 else { return "—" }
        return "\(raw)%"
    }
}

public enum MenuBarBatteryDisplay: String, CaseIterable, Identifiable {
    case iconOnly
    case individualPercentages

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .iconOnly: "Icon only"
        case .individualPercentages: "Individual percentages"
        }
    }
}
