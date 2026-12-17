#if DEBUG
import CoreGraphics

/// Text as recognition returns it for an English Weapon Stats screenshot, shown by the scan sheet
/// when the app is launched with `-scanStatsSample`: confident values, a partly readable label,
/// a field with two values and one that is missing.
nonisolated enum StatsScanSample {
    static let lines: [RecognizedLine] = [
        RecognizedLine("WEAPON DAMAGE", box: CGRect(x: 60, y: 300, width: 360, height: 40)),
        RecognizedLine("97,950", box: CGRect(x: 60, y: 350, width: 420, height: 100)),
    ] + row("Critical Hit Chance", "30.0%", top: 520)
        + row("Critical Hit Damage", "80.0%", top: 580)
        + row("Headshat Damage", "110.0%", top: 640)
        + row("Damage to Armor", "8.0%", top: 700)
        + row("Damage to Health", "5.0%", top: 760)
        + row("RPM", "650", top: 820)
        + row("Rate of Fire", "700", top: 880)
        + row("Magazine Size", "30", top: 940)
        + row("Reload Speed", "2.17 s", top: 1000)
        + row("Optimal Range", "32 m", top: 1060)

    private static func row(_ label: String, _ value: String, top: CGFloat) -> [RecognizedLine] {
        [
            RecognizedLine(label, box: CGRect(x: 60, y: top, width: 520, height: 40)),
            RecognizedLine(value, box: CGRect(x: 900, y: top, width: 200, height: 40)),
        ]
    }
}
#endif
