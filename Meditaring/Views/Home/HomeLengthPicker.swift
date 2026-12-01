import SwiftUI

/// A practice's page's lengths: the four shared lengths, then this practice's own. Picking it shows
/// hour and minute dials above the lengths, away from Begin, so turning them can't start a sit by accident.
struct HomeLengthPicker: View {
    /// The length picked, as the practice can take it.
    let choice: LengthChoice
    /// Where a newly picked length is kept.
    let slot: Binding<Int>
    /// This practice's own length, in minutes.
    let customMinutes: Binding<Int>
    let lengths: SitLengths
    let offersOpen: Bool
    /// A short page: the dials take less height.
    let compact: Bool

    var body: some View {
        VStack(spacing: 12) {
            if choice == .custom {
                HStack(spacing: 0) {
                    dial("Hours", selection: customPart(\.hours), in: 0...SitLengths.maxHours, unit: String(localized: "h", comment: "The unit after a number of hours, '2 h': a length's picker and the custom length's dial"))
                    dial("Minutes", selection: customPart(\.minutes), in: 0...59, unit: String(localized: "min", comment: "The unit after a number of minutes, '30 min': a length's picker and the custom length's dial"))
                }
                .frame(height: compact ? 96 : 120)
                .transition(.opacity)
            }
            LengthPicker(slot: slot, lengths: lengths, custom: customMinutes.wrappedValue, offersOpen: offersOpen)
            if choice == .open {
                (Hardware.isMac
                    ? Text("No bell. Sit as long as you like, then press Esc and End sit.", comment: "Home, under the lengths with Open chosen, on a Mac: how an open-ended sit ends; 'End sit' names the paused screen's button")
                    : Text("No bell. Sit as long as you like, then tap with two fingers and End sit."))
                    .font(.sans(.footnote))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    // Wraps onto a second line instead of truncating when the controls are short of height.
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
    }

    private func dial(_ title: LocalizedStringKey, selection: Binding<Int>, in values: ClosedRange<Int>,
                      unit: String) -> some View {
        Picker(title, selection: selection) {
            ForEach(values, id: \.self) { Text("\($0) \(unit)").monospacedDigit().tag($0) }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity, maxHeight: 120)
        .clipped()
    }

    /// One dial's share of the custom length. A sit lasts at least a minute, so 0 h 0 min
    /// settles on 0 h 1 min.
    private func customPart(_ part: WritableKeyPath<HoursMinutes, Int>) -> Binding<Int> {
        Binding {
            HoursMinutes(SitLengths.clamped(customMinutes.wrappedValue))[keyPath: part]
        } set: {
            var length = HoursMinutes(SitLengths.clamped(customMinutes.wrappedValue))
            length[keyPath: part] = $0
            customMinutes.wrappedValue = SitLengths.clamped(length.total)
        }
    }
}

/// A length split for the hour and minute dials.
private struct HoursMinutes {
    var hours: Int
    var minutes: Int

    init(_ total: Int) { (hours, minutes) = total.quotientAndRemainder(dividingBy: 60) }

    var total: Int { hours * 60 + minutes }
}

extension LengthChoice {
    /// A practice's chosen length as its page keeps it; nil for an open sit.
    static func savedMinutes(for mode: SessionMode, defaults: UserDefaults = .standard) -> Int? {
        let key = TreeScope.mode(mode).storageKey
        let start = LengthChoice.migrating(minutes: defaults.object(forKey: "sessionMinutes.\(key)") as? Int)
        let choice = LengthChoice(slot: defaults.object(forKey: LengthChoice.storageKey(key)) as? Int ?? start.slot)
            .available(for: mode, defaults: defaults)
        let lengths = defaults.string(forKey: SitLengths.storageKey).flatMap(SitLengths.init(rawValue:)) ?? SitLengths()
        let custom = defaults.object(forKey: LengthChoice.customKey(key)) as? Int ?? start.custom
        return choice.minutes(lengths: lengths, custom: custom)
    }
}
