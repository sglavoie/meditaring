# iPad and Mac

**Added November 19, 2026.** Meditaring runs on iPad, and on the Mac as the iPad app built with Mac
Catalyst: one target, one bundle identifier (`com.sglavoie.meditaring`), one App Store record, and
the same iCloud sits and settings on every device. Back to the [README](../README.md).

## What each device has

A sit on an iPhone leans on hardware the others lack. `App/Hardware.swift` says what this device
has, and each setting that needs something missing is left out there:

| | iPhone | iPad | Mac |
| --- | --- | --- | --- |
| Haptics (Haptics only, the Haptics breath cue, a Vibration return, taps at each count) | ✓ | — | — |
| Face down for silence | ✓ | — (it hands the breath to haptics) | — |
| Picking the device up after the bell | ✓ | ✓ (the hint just says tap) | — |
| Seasonal app icons | ✓ | ✓ | — |
| Apple Health | ✓ | ✓ | — (`HealthSync.isAvailable` is false) |
| Live Activity | ✓ | — (iPadOS has none) | — (fenced off: ActivityKit is unavailable) |
| Widgets, Siri, the daily reminder | ✓ | ✓ | ✓ |
| Headset and media-key returns | ✓ | ✓ | ✓, unverified |

With no haptics, Settings shows **Return sound** where **Sound & haptics** was (there's nothing
left to choose between), Fine-tuning has no Face down section, and Counting has no bell and tap
switches: the bells always mark the count. A choice synced from an iPhone that this device can't
carry out is read as the nearest one it can (see [Your sits](data.md#settings-in-icloud)), so a sit
is never left silent with nothing to feel.

`Hardware.hasHaptics` takes an iPhone simulator for an iPhone, so the tests, `just sim` and the
screenshots show what a phone does.

## Input

The sit screen is still one big catch button. On a Mac, or an iPad with a keyboard or trackpad:

| | Touch | Mouse, trackpad, keyboard |
| --- | --- | --- |
| A return | Tap | Click, or the space bar |
| Undo the last return | Double tap | Double click, or Command-Z |
| Pause | Two-finger tap | Esc, or a secondary click |
| Discard the sit, after asking | Two-finger tap, then Discard sit | Command-Delete |
| Resume (paused screen) | Resume | Return |
| See the ring after the bell | Pick up or tap | Click, space bar or Esc |
| Another tree (Mac) | Swipe | Drag the tree sideways, or click the arrow at either side |

The home pages are a page-style `TabView`, which on a Mac follows a trackpad's two-finger scroll but
not a click and drag. So on the Mac, dragging the tree 60 points sideways, or flinging it, turns
the page (`mouseDrag` in `Views/Home/TreePage.swift`), the tree following the pointer a little
first; and `PageArrows` (in `Views/WoodControls.swift`) puts an arrow at each side, level with the
tree, named and titled after the tree it goes to.

`SitKeys` (in `Views/SitTouchSurface.swift`) holds the keyboard shortcuts; the secondary click is a
tap recognizer on `SitTouchSurface` with `buttonMaskRequired = .secondary`. The Mac's own text says
click and Esc wherever an iPhone's says tap and two fingers: the sit screen's hint, the line after
the bell, VoiceOver's hint, the introduction's practice area, the guide, an open-ended sit's note
and two Fine-tuning footers. An iPad keeps the touch wording, minus haptics and face down.

## Layout

- The iPad turns every way (`UISupportedInterfaceOrientations~ipad`) and runs in windows of any
  size beside other apps; the iPhone stays portrait.
- The tree grows with the screen. Rows of controls stop at 520 points, centred
  (`controlWidth()` in `Views/Palette.swift`): the lengths and the slide to begin, the paused
  screen's buttons, the summary's and a year's buttons, and the introduction's. Introduction pages
  keep a 560-point measure (`readingWidth()`).
- Settings and the other sheets open as form sheets on iPad and as sheets on the Mac.
- The Mac window starts at whatever size macOS gives it and can't be made smaller than 400 × 640
  points (`MacWindow` in `App/MeditaringApp.swift`). Catalyst draws the iPad layout at 77%, so
  that's about 520 × 830 of the app's own points.

## Mac specifics

- **Sandbox:** the app and the widgets carry `com.apple.security.app-sandbox`, and the app
  `com.apple.security.network.client` for iCloud and `com.apple.security.files.user-selected.read-only`
  for the files picked in an open panel (your music, a copy to restore), as the Mac App Store requires.
  iOS ignores them.
- **Icon:** macOS doesn't round icons, so `AppIcon` has Mac sizes of their own, drawn from
  `Design/Logo/app-icon-mac.svg` on Apple's 824-point tile with its shadow (`just icon` renders
  them). The seasonal icons are iOS only.
- **ActivityKit** doesn't exist under Catalyst: `SitActivityAttributes`, the Live Activity widget
  and `SitLiveActivity` are fenced with `#if !targetEnvironment(macCatalyst)`, and the Mac's
  `SitLiveActivity` does nothing.
- `SessionAudio` and `SoundPreview` import `CoreAudio` for `UnsafeMutableAudioBufferListPointer`,
  which AVFoundation re-exports on iOS but not under Catalyst.

## Building

| Command | What it does |
| --- | --- |
| `just mac-build` | Compile the Mac app, unsigned: a quick check that Catalyst still builds |
| `just mac` | Build, sign and open the Mac app. The first run registers this Mac and the App ID's Mac Catalyst capabilities with the signing team |
| `just mac-dev` | Build and open Meditaring Dev on the Mac, signed to run locally (no Apple account, no iCloud), sandboxed with `scripts/mac-dev.entitlements` so its sample history stays in its container, fresh each time |
| `just mac-archive` / `just mac-upload` | Archive the Mac app and export it to `build/export-mac`, or upload it; the export check looks for the production push environment under its macOS name |
| `just screenshots "" ipad` | The 13-inch iPad's App Store images (2064 × 2752), as for the iPhone |
| `just screenshots "" mac` | The Mac's App Store images (2880 × 1800), from the Mac build launched in the background, muted ([how](../Design/AppStore/README.md)) |

`just sim` and `just test` use the iPhone simulator as before; `MEDITARING_SIMULATOR="iPad Pro
13-inch (M5)" just sim` runs the iPad.

## Before the first iPad and Mac release

1. Done November 19, 2026: this Mac's Xcode is signed in to the team, and `just mac` registered
   the Mac (`-allowProvisioningDeviceRegistration`, which `xcodebuild` needs to add a device) and
   signed the app and widgets with iCloud, the App Group, push (as `com.apple.developer.aps-environment`)
   and HealthKit, which Apple accepts for Mac Catalyst.
2. In App Store Connect, add the macOS platform to the existing record (Mac Catalyst apps share
   the iOS app's record), then upload with `just mac-upload` beside `just upload`.
3. Screenshots: `just screenshots` makes the iPad's and the Mac's too, with captions of their own
   where the iPhone's wouldn't be true (`deviceCaptions` in `Design/AppStore/scenes.json`).
4. Nothing changes in the CloudKit schema: the Mac and iPad read and write the same records.

## Not yet verified

- Dragging the trees and clicking the arrows on the Mac: laid out and seen, but not clicked.
- The space bar, Esc, Return and a secondary click in a sit: built and laid out, but not pressed,
  since driving the Mac app's keyboard from a script takes focus away from the desktop.
- Sits syncing between an iPhone and an iPad or a Mac, and settings following.
- The Mac's media keys and AirPods marking returns, and whether the Mac's display stays awake
  through a long sit (`isIdleTimerDisabled`).
- Head tracking with AirPods on an iPad and a Mac.
- The iPad in landscape and Split View (the simulator can't be turned headless; the Mac's wide
  window, which lays out the same way, looks right).
- Widgets on an iPad home screen and on the Mac desktop, and the Begin a Sit control on macOS.
- The French and Spanish lines written for the Mac and iPad, which await native review like the rest.
