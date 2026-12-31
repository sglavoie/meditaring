# Meditaring

An eyes-free meditation companion for iPhone, iPad and Mac. Each sit is paced by **cyclic sighing**: a nasal
inhale, a short top-up inhale, then a long exhale through the mouth. When you notice your mind
has wandered, you tap to mark a **return**. Every sit grows a ring on your tree.

## Principles

- **Eyes-free.** Sound and haptics carry the breath. The screen is black and works as one big
  catch button.
- **Noticing is the practice.** A return is a success, never a mistake.
- **Allowing is part of it.** Whatever a sit brings up can be there too: the guide asks the
  meditator to let it be, without fixing it or pushing it away, before coming back. In a trial that
  took mindfulness training apart (Lindsay et al., 2018), acceptance was the part that lowered
  stress reactivity; noticing alone didn't.
- **Nothing is taken away.** Missed days leave a thin dormant line. The tree never withers.
- **No medical claims.**

## Practices

Six practices, each with its own tree in its own wood:

- **Natural breath**: unpaced, with breaths to count if you like.
- **Cyclic sigh**: a nasal inhale, a short top-up, then a long exhale.
- **Box breathing**: four counts, or one of its presets.
- **Body scan**: attention moves up through the body, down from the head, or in repeated sweeps.
- **Loving-kindness**: good wishes, from yourself out to all beings.
- **Open awareness**: no anchor, from the opening tone to the bell.

Natural breath and the body scan can close with a few minutes of good wishes for all beings, as
Vipassana sits end with mettā.

## Docs

- [Practices](docs/practices.md): the practices, body scan's pattern, closing with mettā, counting
  breaths, breath timing, the breath cue and open-ended sits.
- [Sound and haptics](docs/sound-and-haptics.md): how sits play, on silent, face down, minute bells,
  the return sound, background sound, your music, headphones, and rendering every sound to a file to hear it.
- [Sitting](docs/sitting.md): opening and closing a sit, catching a drift, the breath light, pausing
  and ending early, sitting on after the bell, the summary and fixing a sit.
- [The tree](docs/tree.md): the tree up close, stats, a year of rings, the app icon, widgets, Siri
  and Control Center.
- [Habits](docs/habits.md): how you feel, a gentle start, why you sit and a daily reminder.
- [Settings](docs/settings.md): how Settings is laid out.
- [Your sits](docs/data.md): kept in iCloud, Apple Health and starting over.
- [Languages](docs/languages.md): what's translated, how the language is chosen and the `l10n`
  recipes; [docs/localization-style.md](docs/localization-style.md) has the words and tone.
- [iPad and Mac](docs/ipad-and-mac.md): what each device has, clicks and keys in a sit, the layout
  on larger screens, and building and releasing the Mac app.
- [Architecture](docs/architecture.md): how the code is laid out, and what still needs a real device.
- [App Store submission](docs/app-store-submission.md) and the
  [localization style](docs/localization-style.md).

## Build

Requires Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen), [just](https://github.com/casey/just)
and `jq`. The `.xcodeproj` is generated and not committed.

| Command | What it does |
|---|---|
| `just device` | Build, sign, install and launch on your paired iPhone |
| `just sim` | Build, install and launch on the simulator |
| `just test` | Run the unit tests on the simulator |
| `just build` | Compile for the simulator |
| `just open` | Open the generated project in Xcode |
| `just devices` | List paired iPhones and simulators |
| `just mac` | Build, sign and open the Mac app (Mac Catalyst) |
| `just mac-dev` | Build and open Meditaring Dev on the Mac, with sample history and no iCloud |
| `just mac-build` | Compile the Mac app without signing it |
| `just sounds [name…]` | Render every synthesized sound, or those named (globs work), to `build-sounds/NAME.wav` with the app's own code (see [Hearing the sounds](docs/sound-and-haptics.md#hearing-the-sounds)) |
| `just sound name…` | Render the sounds named and play them; `just sound-compare` plays the previous render first, and `just sounds-list` lists the names |
| `just voice` | Clean, trim, level and bundle each language's sets of spoken focus names in `Design/Voice/raw/<lang>` |
| `just website` | Serve the website (`website/`, meditaring.sglavoie.com) locally |
| `just website-deploy` | Check and publish the website; a push to `main` that changes it does this too |
| `just screenshots [lang] [device] [scene]` | Capture and caption the App Store images into `build/app-store/<lang>`, in English, French and Spanish or the one language named (see `Design/AppStore/README.md`) |
| `just screenshots-compose [lang]` | Re-caption the last captures, after editing captions, without the simulators |
| `just preview [lang]` | Record and cut the App Store preview video, with the app's own sound, into `build/app-store/<lang>/preview-iphone.mp4` (see `Design/AppStore/README.md`) |
| `just preview-compose [lang]` | Re-cut the last preview takes, after editing `Design/AppStore/preview.json`, without the simulator |
| `just listing-check [lang]` | Check the App Store listings in `Design/AppStore/listing` against App Store Connect's limits |
| `just clean` | Remove build output and the generated project |

`just device-dev` and `just sim-dev` install **Meditaring Dev** beside the real app, with its own
sample history that never syncs to iCloud. In it, a 3-minute sit starts 5 seconds before its end, to test the bell, the
summary and sitting on after the bell without waiting. Other lengths play in full.

Debug builds read a few environment variables, for checking the transitions without touching the
glass: `MEDITARING_DEBUG_BEGIN=natural:3` asks for a sit at launch, `MEDITARING_DEBUG_DONE_AFTER=6`
taps Done on the summary that many seconds in, and `MEDITARING_DEBUG_TREE="3:select=0,5:replay,8:highlight=box,10:page=all"`
drives the trees (`explore`, `zoom=6` and `loupe` look at a tree up close, and `slide` slides the page's knob to begin its sit). `MEDITARING_DEBUG_HOUR=22.5` sets the hour the light on the wood and the
lamplit summary go by. `MEDITARING_DEBUG_YEAR=1` tells that year of rings at launch, whatever the
calendar says. `MEDITARING_DEBUG_SIT="mood=1,10:return,24:return,open"` sits the sit it begins: it
answers the check-in with that rating (-3 to 3), marks a return at each time (seconds into the
sit), and opens the summary a moment after the bell instead of waiting for the phone to be picked
up. `MEDITARING_DEBUG_SETTINGS="soundHaptics/returnSound"`, with the tree's `open=settings` or
`open=practice`, opens a page inside Settings or a practice's settings, and
`MEDITARING_DEBUG_SCROLL=bottom` (or `center`, or a fraction) scrolls a form that far down;
`scripts/settings-capture.sh` uses both to screenshot every Settings page into
`build/settings-audit/`. `MEDITARING_DEBUG_MUTE=1` plays nothing (and skips the ring/silent switch's
probe), and `MEDITARING_DEBUG_SOUNDTRACK=1` keeps a copy of every sound the app plays, with when it
played, in `tmp/soundtrack/` (`Session/DebugSoundtrack.swift`), for the preview video. Pass them to `xcrun simctl launch` with a `SIMCTL_CHILD_` prefix.

Override defaults with `MEDITARING_TEAM` (signing team), `MEDITARING_DEVICE` (iPhone UDID) and
`MEDITARING_SIMULATOR` (simulator name).

iCloud sync needs a paid Apple Developer team: the first `just device` registers the
`iCloud.com.sglavoie.meditaring` container. Debug builds use CloudKit's development
environment. Before a TestFlight or App Store build, deploy the schema to production in the
CloudKit Console, and again whenever a model is added (as `WhyEntry` was) or `Sit` or `WhyEntry`
gains a property (as `Sit.note` did, for carved words).

The App Store checklist, with the privacy policy and support URLs, is in
[docs/app-store-submission.md](docs/app-store-submission.md).
