import AppIntents

/// The practices, as Siri and Shortcuts name them. The raw values are `SessionMode`'s.
enum PracticeOption: String, AppEnum {
    case natural, cyclicSigh, box, bodyScan, lovingKindness, openAwareness

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Practice"
    static let caseDisplayRepresentations: [PracticeOption: DisplayRepresentation] = [
        .natural: "Natural breath",
        .cyclicSigh: "Cyclic sigh",
        .box: "Box breathing",
        .bodyScan: "Body scan",
        .lovingKindness: "Loving-kindness",
        .openAwareness: "Open awareness",
    ]
}

/// Opens the app and begins a sit, so it can start from the Action button, Control Center or
/// Siri without looking for anything: a sit is eyes-free from its first breath.
struct StartSitIntent: AppIntent {
    static let title: LocalizedStringResource = "Begin a Sit"
    static let description = IntentDescription("Opens Meditaring and begins a sit.")
    static let openAppWhenRun = true

    @Parameter(title: "Practice", description: "Leave empty for the practice on screen, or the one sat last.")
    var practice: PracticeOption?

    @Parameter(title: "Minutes", description: "Leave empty for that practice's chosen length.", inclusiveRange: (1, 180))
    var minutes: Int?

    init() {}

    init(practice: PracticeOption?) {
        self.practice = practice
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Begin a \(\.$practice) sit of \(\.$minutes) minutes")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        PendingSit.request(practice: practice?.rawValue, minutes: minutes)
        return .result()
    }
}
