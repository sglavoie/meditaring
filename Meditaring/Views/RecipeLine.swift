import SwiftUI

/// The line above a practice's lengths that says what its sit will be, such as "In 4 + 1, out 8 ·
/// brown noise · soft bell each minute". Every practice shows one, so every page reads the same
/// way, and tapping it opens the practice's settings, where each part of it is set.
struct RecipeLine: View {
    let mode: SessionMode
    let open: () -> Void
    @AppStorage(BoxTiming.storageKey) private var box = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sigh = SighTiming()
    @AppStorage(BreathCounting.storageKey) private var counting = BreathCounting()
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    /// Haptics only, where the device has haptics to carry it.
    private var hapticsOnly: Bool { storedHapticsOnly && Hardware.hasHaptics }
    @AppStorage private var breathSound: BreathSound
    @AppStorage private var guidedStart: GuidedStart
    @AppStorage private var speaksFocuses: Bool
    @AppStorage private var focusCue: FocusCue
    @AppStorage(FocusParts.storageKey) private var focusParts = FocusParts.standard
    @AppStorage(ScanPattern.storageKey) private var scanPattern = ScanPattern.default
    @AppStorage(SweepMinutes.storageKey) private var sweepMinutes = SweepMinutes.standard
    @AppStorage private var mettaClose: MettaClose
    @AppStorage private var remindsToAllow: Bool
    @AppStorage private var background: BackgroundSound
    @AppStorage private var music: SitMusic
    @AppStorage private var minuteBells: Bool
    @AppStorage private var minuteBell: MinuteBell

    init(mode: SessionMode, open: @escaping () -> Void) {
        self.mode = mode
        self.open = open
        _breathSound = AppStorage(wrappedValue: .tones, BreathSound.storageKey(mode))
        _guidedStart = AppStorage(wrappedValue: GuidedStart(), GuidedStart.storageKey(mode))
        _speaksFocuses = AppStorage(wrappedValue: true, SessionController.speaksFocusesKey(mode))
        _focusCue = AppStorage(wrappedValue: .default, FocusCue.storageKey(mode))
        _remindsToAllow = AppStorage(wrappedValue: true, SessionController.remindsToAllowKey(mode))
        _background = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
        _music = AppStorage(wrappedValue: SitMusic(), SitMusic.storageKey(mode))
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
        _minuteBell = AppStorage(wrappedValue: MinuteBell.standard, MinuteBell.storageKey(mode))
        _mettaClose = AppStorage(wrappedValue: MettaClose(), MettaClose.storageKey(mode))
    }

    private var recipe: SitRecipe {
        SitRecipe(mode: mode, box: box, sigh: sigh, counting: counting, breathSound: breathSound,
                  guidedStart: guidedStart, speaksFocuses: speaksFocuses,
                  focusCue: focusCue, focusParts: FocusParts.clamped(focusParts),
                  scanPattern: scanPattern, sweepMinutes: SweepMinutes.clamped(sweepMinutes),
                  mettaClose: mode.offersMettaClose ? mettaClose : MettaClose(),
                  remindsToAllow: remindsToAllow, background: background, music: music, minuteBells: minuteBells,
                  minuteBell: minuteBell, hapticsOnly: hapticsOnly)
    }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 6) {
                Text(recipe.line)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    // Wraps onto its second line rather than truncating when the page is short of height.
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
                Image(systemName: "chevron.forward")
                    .font(.sans(.caption2, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            // Air above and below, so a line wrapped onto two doesn't sit flush against the pill's edges.
            .padding(.vertical, 4)
        }
        .buttonStyle(.woodQuietSmall)
        .animation(Motion.change, value: recipe)
        .accessibilityLabel("\(mode.title) settings")
        .accessibilityValue(recipe.line)
        .accessibilityHint("The timing, voice, background sound and bells for this practice.")
    }
}
