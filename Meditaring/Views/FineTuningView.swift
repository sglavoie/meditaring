import SwiftUI

/// The finer settings, each already set as most people like it, on a page of their own.
struct FineTuningView: View {
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    /// Haptics only, where the device has haptics to carry it.
    private var hapticsOnly: Bool { storedHapticsOnly && Hardware.hasHaptics }
    @AppStorage(SessionController.keepSittingKey) private var keepSitting = false
    @AppStorage(SessionController.faceDownSilencesKey) private var faceDownSilences = true
    @AppStorage(SpatialSound.key) private var spatial = SpatialSound.defaultOn
    @AppStorage(SpatialSound.followsHeadKey) private var followsHead = false
    /// Set when motion was refused, so the footer points to the Settings app.
    @State private var motionDenied = false
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    @AppStorage(BreathLight.key) private var breathLight = BreathLight.defaultOn
    @AppStorage(SeasonalIcon.key) private var iconFollowsSeasons = false
    @AppStorage(LaunchSound.key) private var launchSound = LaunchSound.defaultOn
    @AppStorage(Mood.ratingsKey) private var ratesMood = Mood.ratingsDefault

    private var headphonesFooter: String {
        var text = String(localized: "With headphones, a sit's sounds sit around you instead of inside your head: the breath just in front, the voice beside it, the bells ahead and to the right, a return close by on the left, and a singing bowl behind you. The phone's speaker plays the sit as before.", comment: "Fine-tuning, Headphones: the footer")
        if spatial {
            text += "\n\n" + String(localized: "With AirPods that follow your head, the sounds can also stay where they are in the room when you turn. This asks to use motion, once.", comment: "Fine-tuning, Headphones: the footer, its second paragraph, for AirPods that follow the head")
        }
        if motionDenied {
            text += " " + String(localized: "Motion is turned off for Meditaring: allow it in the Settings app, under Privacy & Security, Motion & Fitness.", comment: "Fine-tuning, Headphones: the footer, its last sentence, when motion access was refused; names the Settings app's own sections")
        }
        return text
    }

    var body: some View {
        PaletteForm {
            fineTuning
        }
        .navigationTitle("Fine-tuning")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Placing the sounds around the listener, and keeping them still as the head turns.
    private var headphonesSection: some View {
        Section {
            Toggle(isOn: $spatial.animation()) {
                Label("Place sounds around you", systemImage: "person.wave.2")
            }
            .changedMark(spatial != SpatialSound.defaultOn)
            if spatial {
                Toggle(isOn: Binding { followsHead && !motionDenied } set: { on in
                    guard on else { return followsHead = false }
                    HeadTracker.requestAccess { allowed in
                        motionDenied = !allowed
                        followsHead = allowed
                    }
                }) {
                    Label("Keep sounds still as you turn", systemImage: "airpods")
                }
                .changedMark(followsHead && !motionDenied)
            }
        } header: {
            Text("Headphones").sectionTitle()
        } footer: {
            Text(headphonesFooter)
        }
        .onAppear { motionDenied = SpatialSound.motionRefused }
    }

    @ViewBuilder
    private var fineTuning: some View {
        // Face down hands the breath to haptics, so it's only for a device that has them.
        if Hardware.hasHaptics {
            Section {
                Toggle(isOn: $faceDownSilences) {
                    Label("Face down for silence", systemImage: "iphone.slash")
                }
                .disabled(hapticsOnly)
                .changedMark(!faceDownSilences)
            } header: {
                Text("Face down").sectionTitle()
            } footer: {
                Text("Lets a sit go silent while the phone lies face down, with two soft taps to say so, and haptics carry it on, even when it plays sound only. Screen taps don't count then, but a headset press does. Turn it back up and the sound returns mid-breath. It goes by the motion sensor, not light, so it works the same in a dark room.")
            }
        }
        headphonesSection
        BreathTonesSection()
        Section {
            Toggle(isOn: $keepSitting) {
                Label("Keep sitting after the bell", systemImage: "hourglass")
            }
            .changedMark(keepSitting)
        } header: {
            Text("When time is up").sectionTitle()
        } footer: {
            keepSittingFooter
        }
        Section {
            SitScreenText(
                prompt: String(localized: "in through the nose", comment: "The sit screen: the words under the breath ring, while breathing in (also in Fine-tuning's preview)"),
                showHint: showHint,
                promptOpacity: restingPrompt,
                hintOpacity: dims ? SitTextBrightness.hint(forPrompt: level) : SitTextBrightness.brightHint
            )
            .overlay {
                if breathLight {
                    BreathGlowPreview()
                        .transition(.opacity)
                }
            }
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets())
            .accessibilityElement()
            .accessibilityLabel("Preview of the sit screen")
            Toggle(isOn: $showHint) {
                Label("Show tap hint", systemImage: "hand.tap")
            }
            .changedMark(!showHint)
            Toggle(isOn: $breathLight.animation()) {
                Label("Breath light", systemImage: "sun.haze")
            }
            .changedMark(breathLight != BreathLight.defaultOn)
            Toggle(isOn: $dims.animation()) {
                Label("Dim text during a sit", systemImage: "moon")
            }
            .changedMark(!dims)
            if dims {
                HStack {
                    Image(systemName: "sun.min")
                        .foregroundStyle(.secondary)
                    Slider(value: $level, in: SitTextBrightness.levelRange)
                        .accessibilityLabel("Dimmed text brightness")
                    Image(systemName: "sun.max")
                        .foregroundStyle(.secondary)
                }
                .changedMark(level != SitTextBrightness.defaultLevel)
            }
        } header: {
            Text("Sit screen").sectionTitle()
        } footer: {
            sitScreenFooter
        }
        // The Mac keeps the icon the app ships with.
        if Hardware.changesIcon {
            Section {
                Toggle(isOn: $iconFollowsSeasons) {
                    Label("Follow the seasons", systemImage: "leaf")
                }
                .changedMark(iconFollowsSeasons)
                .onChange(of: iconFollowsSeasons) { _, follows in SeasonalIcon.apply(following: follows) }
            } header: {
                Text("App icon").sectionTitle()
            } footer: {
                Text("The icon changes with the seasons where you are: a green night in spring, a warm one in summer, the ring turned amber in autumn and frosted in winter. iOS says so each time it changes.")
            }
        }
        Section {
            Toggle(isOn: $ratesMood) {
                Label("Rate how you feel", systemImage: "face.smiling")
            }
            .changedMark(ratesMood != Mood.ratingsDefault)
        } header: {
            Text("How you feel").sectionTitle()
        } footer: {
            Text("Before each sit, one tap says how you feel, from very unpleasant to very pleasant, and that tap begins it. Its summary asks again. The stats then show how your feelings change over each practice. Either rating can be skipped.")
        }
        Section {
            Toggle(isOn: $launchSound) {
                Label("Sound as the app opens", systemImage: "drop")
            }
            .changedMark(launchSound != LaunchSound.defaultOn)
        } header: {
            Text("Opening").sectionTitle()
        } footer: {
            Text("As the app opens, the drop is heard landing in still water and a soft low C ripples out from it. It stays quiet with the phone on silent, over other audio, and with Haptics only.")
        }
    }

    /// How a sit past the bell is ended, by touch or, on a Mac, from the keyboard.
    private var keepSittingFooter: Text {
        let minutes = Int(SessionPlan.overtimeLimit / 60)
        return Hardware.isMac
            ? Text("The bell still rings, then the sit carries on unpaced for as long as you like: the cues stop and you breathe naturally. After a cyclic sigh or box breathing, this is a good way to sit longer than the breathwork itself. Clicks still mark returns. To end it, press Esc, then End sit. The extra time is counted in the sit and grows its ring. A sit carries on for up to \(minutes) minutes past the bell, then ends on its own and is kept.", comment: "Settings, Fine-tuning, When time is up: the footer, on a Mac; 'End sit' names the paused screen's button")
            : Text("The bell still rings, then the sit carries on unpaced for as long as you like: the cues stop and you breathe naturally. After a cyclic sigh or box breathing, this is a good way to sit longer than the breathwork itself. Taps still mark returns. To end it, tap with two fingers, then End sit. The extra time is counted in the sit and grows its ring. A sit carries on for up to \(minutes) minutes past the bell, then ends on its own and is kept.")
    }

    /// The sit screen's footer quotes its hint, which a Mac words for click and keyboard, and says
    /// the light goes dark face down, which only an iPhone does.
    private var sitScreenFooter: Text {
        let seconds = Int(SitTextBrightness.brightSeconds)
        let sits = SitTextBrightness.hintRetiresAfter
        if Hardware.isMac {
            return Text("The preview shows the screen as it looks for most of a sit. The text starts bright for the first \(seconds) seconds, then fades to the level set here. Turn dimming off if your screen is already dim. The hint (\"Click or press Space… Press Esc to pause\") goes on its own after \(sits) sits; turn it back on here if you'd like it.\n\nBreath light, shown breathing in the preview, fills the screen with a soft warm glow on each inhale and lets it ebb on each exhale, for the cyclic sigh and box breathing. In a dim room it shows through closed eyelids, so the breath can be followed without a sound.", comment: "Settings, Fine-tuning, Sit screen: the footer, on a Mac; the quoted hint is the sit screen's, shortened")
        }
        if !Hardware.hasHaptics {
            return Text("The preview shows the screen as it looks for most of a sit. The text starts bright for the first \(seconds) seconds, then fades to the level set here. Turn dimming off if your screen is already dim. The tap hint (\"Tap anywhere… Two-finger tap to pause\") goes on its own after \(sits) sits; turn it back on here if you'd like it.\n\nBreath light, shown breathing in the preview, fills the screen with a soft warm glow on each inhale and lets it ebb on each exhale, for the cyclic sigh and box breathing. In a dim room it shows through closed eyelids, so the breath can be followed without a sound.", comment: "Settings, Fine-tuning, Sit screen: the footer, on an iPad, which has no face down; the quoted hint is the sit screen's, shortened")
        }
        return Text("The preview shows the screen as it looks for most of a sit. The text starts bright for the first \(seconds) seconds, then fades to the level set here. Turn dimming off if your screen is already dim. The tap hint (\"Tap anywhere… Two-finger tap to pause\") goes on its own after \(sits) sits; turn it back on here if you'd like it.\n\nBreath light, shown breathing in the preview, fills the screen with a soft warm glow on each inhale and lets it ebb on each exhale, for the cyclic sigh and box breathing. In a dim room it shows through closed eyelids, so the breath can be followed without a sound. It goes dark while the phone lies face down.")
    }

    private var restingPrompt: Double {
        dims ? level : SitTextBrightness.brightPrompt
    }
}

#Preview {
    NavigationStack { FineTuningView() }
}
