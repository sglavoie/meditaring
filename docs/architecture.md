# Architecture

How the code is laid out, and what still needs a real device. Back to the [README](../README.md).

## Architecture

- `App/SitStore.swift` opens the SwiftData store with CloudKit mirroring to
  `iCloud.com.sglavoie.meditaring`. If CloudKit can't be set up it opens the same local store
  without sync, so no sit is lost. It opens through a versioned schema (`Model/SitSchema.swift`):
  `SitSchemaV0` describes the early store with moods but no notes or `WhyEntry`.
  `SitMigrationPlan` adds those in `SitSchemaV1`, then adds `uuid` in today's `SitSchemaV2`.
  A later change to `Sit` or `WhyEntry` adds a version and a lightweight stage. Fields are only
  ever added, never renamed, retyped or removed.
- Each sit has a stable ID of its own, `Sit.uuid` (not `id`, which `@Model` already uses for the
  store's identifier). It's optional because a migration would give every older sit the same
  default: new sits get one when they're made, `SitSnapshot` carries it through undo and redo, and
  `SitIdentity.backfill` gives older sits theirs on launch. Apple Health still finds a sit's
  samples by its start time.
- `App/SettingsSync.swift` mirrors the settings that follow the meditator (`SettingsSync.syncedKeys`)
  between `UserDefaults` and `NSUbiquitousKeyValueStore`, behind a `SettingsCloud` protocol so
  tests use a store kept in memory. It watches `UserDefaults.didChangeNotification` and sends the
  synced keys that changed; another phone's change is written into `UserDefaults`, where
  `@AppStorage` picks it up. `MeditaringApp` starts it only when the build has a CloudKit
  container. A new setting is added to `syncedKeys` or left out by the rule in
  [Your sits](data.md#settings-in-icloud), and listed in its table.
- `Model/SettingChanges.swift` says which settings differ from the app's own, for the mark on a
  changed row (`changedMark`, in `Views/ChangedMark.swift`) and on the rows that open its page,
  and which keys **Reset this practice** removes. Rows marking another page's settings read it
  through `SettingsWatch`, which follows `UserDefaults.didChangeNotification`. A new setting gets
  its rule there beside its row's mark.
- `Session/SessionPlan.swift` describes the whole session as a pure function of elapsed time.
  The audio thread and the UI both derive the breath from it. `CatchLog` holds the debounced returns.
- `Session/NoiseGenerator.swift` synthesizes the background noises and tones, and
  `Session/SingingBowl.swift` the bowls, with `Session/BowlMeditation.swift` playing seven of them
  by its rules, split left, middle and right for headphones; `Session/SoundPreview.swift` plays one alone while it's
  being chosen, and rings a minute bell to try it.
- `Model/MinuteBell.swift` lists the minute bells, and `Session/BellSynth.swift` renders each one
  from its modes with Accelerate (the singing bowl reuses `StruckBowl`).
- `Session/SessionAudio.swift` synthesizes the cues, chime and bells in an
  `AVAudioSourceNode`. Only `Atomic`s cross between threads: frames rendered and chime requests.
- `Session/RemoteCatchInput.swift` handles headset and Lock Screen catches, and resumes a paused sit.
- `Session/FaceDown.swift` tells from the accelerometer when the phone lies face down; the sit's
  audio then mutes without stopping its clock.
- `Session/PauseLog.swift` holds a sit's pauses. Sit time comes from the audio clock, which stands
  still while paused; pause lengths come from a wall clock.
- `Session/SessionController.swift` is the main-actor state machine. It keeps the screen awake,
  ticks the session and saves the `Sit` every 10 s, so a killed app still keeps its ring.
- `App/HealthSync.swift` writes Mindful Minutes and State of Mind samples, and removes a sit's
  samples when it's undone or deleted. `Model/Mood.swift` is the seven-step rating.
- `Model/Why.swift` holds the meditator's reasons (`WhyEntry`, synced like `Sit`), decides when
  one comes back before a sit, and writes the plain text export.
- `Model/StartingPlan.swift` lays out the starting plan and works out today's day from the days sat;
  `Views/IntroView.swift` is the introduction and `Views/PlanCard.swift` the day on the home screen.
- `Model/Reminder.swift` decides when the daily reminder comes and what it says;
  `App/Reminders.swift` schedules it as local notifications.
- `Model/SitStats.swift` works out the stats screen's numbers from plain `SitRecord`s.
- `Model/DayLight.swift` says when it's dark out, where the sun's light falls from and what a ring is
  named; `Session/ReturnChime.swift` renders the summary's bell notes.
- `Rings/Season.swift` gives each ring its season; `Model/Milestones.swift` marks the sits that leave
  a knot; `Rings/HeartwoodMerge.swift` works out how rings move into the heartwood from one day to
  the next; `Rings/WoodSheen.swift` is the light that follows the phone's lean.
- `Rings/WoodSheen.swift` also sets the sun over the slice as a sit begins (`Sunset`, driven by
  the `woodSunset` environment value from `HomeView`) and raises it on the summary.
- `Model/TreeLine.swift` decides what the line under the tree says, one thing at a time;
  `Model/SummaryNote.swift` the one thing beside a summary's ring (`SummaryAside`);
  `Rings/SpecimenTree.swift` grows the made-up tree that `Views/TreeKeyView.swift` reads the wood
  from; `Views/Motion.swift` holds the four kinds of motion and the resting tree's breath.
- `Model/TreeHint.swift` decides which hint the trees tell, and when; `Model/YearOfRings.swift`
  decides when a year is told and what it held, and `Views/YearRingView.swift` tells it;
  `Model/SeasonalIcon.swift` picks the season's icon.
- `Model/HomeState.swift` holds what the home screen decides from the sits, the date and the
  settings: the welcome, the hint to tell, the year to offer, today's plan day, whether undo is
  offered and the line under the tree. `Views/Home/` holds the home screen: `HomeView.swift` (the
  pages, sheets and how a sit begins), `TreePage.swift` (one tree and what's under it),
  `TreeMenu.swift`, `HomeLengthPicker.swift`, `GroupChips.swift`, `RingCallout.swift`,
  `Breathing.swift`, `TreeScope.swift` and the Debug `DebugTree.swift`.
- `Rings/RingLayout.swift` is the pure layout (one ring per sit, a dormant line for gaps of two
  or more days). `Rings/TreeRingView.swift` draws it with `Canvas`, animating highlights, replays
  and the newest ring's growth, and finds the ring under a tap. `Rings/Forest.swift` lays every
  tree out once per change to the sits, so redrawing every frame stays cheap.
  `Rings/RingSelection.swift` says which rings a tap picks (a day's sits together at home, each ring
  alone up close) and how the arrows step; `Rings/RingFacts.swift` gathers a ring's finer details, and
  `Views/ExploreView.swift` shows them beside the zoomable tree and its magnifier.
- `Views/SessionView.swift` lays the sit over the home screen (`SessionLayer`) rather than presenting
  it, so it can fade in as night and out as dawn, and the summary can carry its tree home.
- `App/Hardware.swift` says what this device has that an iPhone's sits count on: haptics, a motion
  sensor, changeable icons. Settings needing one are left out on an iPad or a Mac, and synced
  choices needing one are read as the nearest that works (`ReturnSound.playable`,
  `BreathSound.playable`, `BreathCounting.saved`, and the gates at the top of
  `SessionController.begin`). See [iPad and Mac](ipad-and-mac.md).
- `Shared/` is compiled into the app and the `MeditaringWidgets` extension: the App Group, the
  `StartSitIntent` and the Live Activity's attributes. `App/TreeSnapshot.swift` draws the tree for
  the widget; `Session/SitLiveActivity.swift` keeps the Live Activity in step with the sit.

## Not yet verified (needs a real device)

- iPad and Mac: signing for the Mac, sync between devices, media keys, landscape and Split View on
  an iPad; the list is in [iPad and Mac](ipad-and-mac.md#not-yet-verified).

- iPhone Duo: the outer display is checked in the simulator (home pages, a sit, the summary, Explore,
  the introduction), where short pages close up their rows; Settings, Last sit and the custom
  length's dials there, and everything on the inner display, which the simulator can't unfold to.

- Sits syncing between two iPhones, and coming back after a reinstall.
- Catches from AirPods and the Lock Screen while locked. The simulator has no media remote.
- How the cue tones sound and how well the haptics pace the breath.
- How the spoken focus names sound over the background sound, and whether they carry on with the phone locked.
- Saving to Apple Health: the access prompt, the samples in the Health app, and their removal on undo.
  The dev variant signs without entitlements, so Health is unavailable there.
- The daily reminder: the permission prompt, the notes arriving, and today's going quiet after a sit.
- Battery use over a 15-minute sit with the screen on.
- Two-finger taps on glass, and pausing for a real call or for AirPods taken out.
- Why you sit: the line syncing to a second iPhone, and the export landing in Files, Notes and Mail
  from the share sheet.
- Restoring a copy: choosing the exported JSON in Files on an iPhone and on the Mac, and the
  restored sits reaching a second phone through iCloud.
- The widgets, the Begin a Sit control and the Siri phrases on a phone; and the Live Activity's
  Lock Screen and Dynamic Island views, which the simulator's screenshots don't show. The first
  `just device` after these were added has to register the App Group for signing. Meditaring Dev
  signs without entitlements, so its widget shows a seedling rather than the tree.
- Swiping between trees: the outline melting into the next practice's shape needs a finger.
- The light on the wood following the phone's lean (the simulator has no motion), and whether the
  lifelike drawing keeps swipes and replays smooth on an older phone.
- How the swell and rising tone feel and sound while holding **Begin**.
- The returns played back as notes on the summary (the simulator can't tap during a sit), and
  whether they sit well over the closing bell as it rings out.
- How bright the breath light is through closed eyelids, and the first ring's drop (the dev variant
  always has a sample history).
- The sunset as a sit begins and the sunrise on the summary: whether 1.5 s of sunset before a
  nightfall delayed by 0.55 s reads as a sunset rather than a lag, and whether the dusk is too dark.
- The grain under Begin: whether nine ticks feel like wood or like a ratchet, and how strong they are.
- Hear its returns in Explore, and the low C under the closing bell and under a first ring's drop.
- A year of rings with real history (the dev variant's sample sits work with `MEDITARING_DEBUG_YEAR`).
- The seasonal icons on a home screen, and the alert iOS shows as they change.
- Today's ring waiting: whether the dotted line reads as a place set rather than a nag, and whether
  the new ring lands on it in the summary.
- The opening sound on the phone's speaker and in AirPods, and that it stays quiet on silent.
- Carved words cut into the wood: legibility in Explore and on a print, and drawing speed while
  pinching a tree with many carved rings.
- The wallpaper on a real Lock Screen, behind the clock, and the StandBy widget at night.
- A year's tune with real history (`MEDITARING_DEBUG_YEAR=1`).
- Face down for silence: whether the accelerometer keeps reporting with the phone locked, and how
  the taps feel through a cushion.
- Body scan's sweeps and the closing mettā: whether the turn bells read as head and feet with eyes
  closed, whether the whole-body bell is told apart from them, and the synthesized "may all beings
  be well" until it's recorded in each language.
- The line above the lengths: whether a long one (box breathing with a background sound and minute
  bells) wraps cleanly onto two lines on the smallest phones.
- The trunk marks as icons in menus and in the toolbar, at their small sizes, in light and dark.
- A ring picked in ink with its light edge: whether it reads on dark heartwood and under the lamp.
- The breath light in the gold of now, a little deeper than the peach it was: how it shows through
  closed eyelids.
