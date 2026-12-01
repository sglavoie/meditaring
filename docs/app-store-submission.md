# App Store submission

**Written November 7, 2026; brought up to date November 11, 2026, for 1.1 in French and Spanish.** What Apple asks for before Meditaring can be accepted on the App Store,
what is already done, and what is left. Apple's rules change: re-read the
[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) and the
[App Privacy details](https://developer.apple.com/app-store/app-privacy-details/) before submitting.

## Summary

- **The website is ready to deploy.** `website/` holds the home page, privacy policy and support page
  for `meditaring.sglavoie.com`, served by Cloudflare as Launchgrid's is. `just website` previews
  it, `just website-deploy` publishes it, and a push to `main` that touches `website/` does too.
- **The app links to both pages** from Settings › About, and ships a privacy manifest.
- **Live since November 7, 2026.** Cloudflare Access (Zero Trust) puts every new `*.sglavoie.com`
  host behind a login, so the site needed a public bypass like `launchgrid.sglavoie.com`'s. Keep it:
  `curl -I https://meditaring.sglavoie.com/` must answer 200, not a 302 to the Access login, since
  App Review can't sign in.
- **Before entering the URLs:** check that `meditaring@sglavoie.com` receives mail (the domain's
  mail is on iCloud+, under Custom Email Domain). Support URL rule 1.5 needs a working contact.
- **A release build archives, signs and exports.** `just archive` makes `build/export/Meditaring.ipa`
  and checks it's signed for production; `just upload` sends one to App Store Connect, and
  `just upload --bumped` raises the build number first and commits it once the upload succeeds. Checked on
  November 9, 2026: 1.0 (1), production push and CloudKit environments, App Group on both targets.
- What's left: the App Store Connect record and paperwork, the CloudKit schema, screenshots, and the
  real-device checks.
- **iPad and Mac:** the app now also runs on iPad and, through Mac Catalyst, on the Mac, under the
  same record. What they add before release (Mac signing, the macOS platform in App Store Connect,
  iPad and Mac screenshots) is in [iPad and Mac](ipad-and-mac.md#before-the-first-ipad-and-mac-release).
- **1.1 adds French and Spanish, iPad and Mac, and the lasting sit ID.** `MARKETING_VERSION` is 1.1 in `project.yml`; the listing,
  screenshots and website exist in all three languages. What's left for it is in
  [Releasing 1.1](#releasing-11-french-and-spanish).

## URLs for App Store Connect

| Field | URL | Required |
| --- | --- | --- |
| Privacy Policy URL | `https://meditaring.sglavoie.com/privacy/` | Yes, for every app (5.1.1(i)), and HealthKit apps must have one (5.1.3) |
| Support URL | `https://meditaring.sglavoie.com/support/` | Yes; must lead to real contact information (1.5) |
| Marketing URL | `https://meditaring.sglavoie.com/` | No |

These are the English listing's. The French and Spanish listings take the same pages in their
language: `https://meditaring.sglavoie.com/fr/privacy/`, `/fr/support/` and `/fr/`, and
`https://meditaring.sglavoie.com/es/privacy/`, `/es/support/` and `/es/`. Every page has the
other two languages, linked with `hreflang` and from the footer, and `scripts/check-website.sh`
fails if one is missing.

Guideline 2.1(a) rejects "empty websites and other temporary content", so deploy the site before
entering these. Once the app is approved, replace "Coming soon to the App Store" (the hero badge and
"Get Meditaring", in `fr/` and `es/` too) with the App Store link, using Apple's official badge from the
[marketing resources](https://developer.apple.com/app-store/marketing/guidelines/). The repository
is private, so unlike Launchgrid the site has no source-code links and support is by email.

## What's done in the app

| Requirement | Change |
| --- | --- |
| Privacy policy linked **inside the app** (5.1.1(i)) and an easy way to contact the developer (1.5) | Settings › About: "Support" and "Privacy Policy" (`Views/SettingsView.swift`, `App/SiteLinks.swift`), with the version and build in the footer, which the support page asks people to quote |
| Privacy manifest | `Meditaring/PrivacyInfo.xcprivacy` and `Widgets/PrivacyInfo.xcprivacy`: no tracking, no collected data; user defaults for the app's own settings (`CA92.1`) and the App Group shared with the widgets (`1C8F.1`). No other required-reason API is used (no file timestamps, boot time, disk space or keyboard lists) |
| Export compliance | `ITSAppUsesNonExemptEncryption = false` in `project.yml` |
| HealthKit purpose strings | `NSHealthUpdateUsageDescription` is set. The app reads nothing (`read: []`), but App Store Connect rejects an upload with the HealthKit entitlement and no `NSHealthShareUsageDescription` (found on the first upload, November 9, 2026), so that one is set too and says the app reads nothing |
| HealthKit visible in the UI (2.5.1) | Settings › Your sits › Apple Health, off until turned on |
| No medical claims (1.4.1) | The app, the guide's Take care notes and the website make none. Keep it that way in the description |

## Order of work

1. **App Store Connect › Apps › + › New App**: iOS, name "Meditaring", primary language English (U.S.
   or Canada), bundle ID `com.sglavoie.meditaring` (already registered by automatic signing), SKU
   `meditaring-ios`, Full Access. If the name is taken, pick a variant ("Meditaring: Meditate by
   ear"): the name in the store doesn't have to match the one under the icon.
2. **CloudKit schema** (below), once the 1.0 model is final.
3. `just upload`, then **TestFlight** › internal testing on your own iPhone. TestFlight builds use
   the *production* CloudKit environment and the App Store's signing, so this is the first time the
   real sync, HealthKit, widgets and push are exercised together. Work through the real-device list.
4. Screenshots, metadata, App Privacy, age rating (sections below).
5. Pick the build on the version page, add the review notes, and **Add for Review**. Choose a manual
   release, so approval doesn't publish it before the website's badge is ready.

## Releasing 1.1 (French and Spanish)

Ready in the repository on November 11, 2026: every catalog translated (`just l10n-check`
passes), the tests pass, `MARKETING_VERSION` is 1.1, and each language has its listing
(`Design/AppStore/listing/<lang>.md`, `just listing-check`), screenshots (`just screenshots`
into `build/app-store/<lang>`) and website pages (`website/public/fr/`, `/es/`). The rest is the
developer's, in this order:

1. **Native speakers review the text.** `just l10n-review fr` and `just l10n-review es` export
   each language for its reviewer; send them the listing files and the website's `fr/` and `es/`
   pages (both privacy policies especially) too. Apply their changes, then `just l10n-check`,
   `just listing-check` and `scripts/check-website.sh` again.
2. **Deploy the website** (push `website/` to `main`, or `just website-deploy`) and check that
   `/fr/`, `/fr/privacy/`, `/fr/support/` and the `/es/` ones answer 200, so the localized URLs
   exist before they're entered.
3. **Walk through each language** on the simulator, or a Parallels VM if it could steal focus
   (never the MacBook): with the simulator's or app's language set to French, then Spanish, check
   first launch and the introduction, every practice with its voice, the summary, stats, the tree
   up close, reminders, widgets, the Live Activity, the Siri and Shortcuts phrases, the Apple
   Health prompts, and changing the language in **Settings › Apps › Meditaring › Language**
   while the app is running.
4. **`just upload --bumped`**, then give the TestFlight build to the native speakers (external
   testing needs a short beta review the first time). Fix what they find and upload again.
5. **App Store Connect › the app › + Version › 1.1.** Add **French** and **Spanish** under
   Localizable Information (the language menu at the top of the version page). For each language,
   paste its name, subtitle, keywords, promotional text, description and what's new from its
   `listing/<lang>.md`, enter its privacy policy URL (App Privacy, with that language chosen) and its support
   and marketing URLs (the version page), and upload its screenshots from `build/app-store/<lang>`.
   French takes `https://meditaring.sglavoie.com/fr/privacy/`, `/fr/support/` and `/fr/`;
   Spanish the `/es/` ones. A language left without screenshots shows the English ones.
6. Pick the build, keep the review notes (English is fine for App Review), and **Add for Review**
   with a manual release. Submit the macOS 1.1 version (after **+ Add platform › macOS** and
   `just mac-upload`) at the same time, with the `mac/` screenshots; see
   [iPad and Mac](ipad-and-mac.md#before-the-first-ipad-and-mac-release).

Not done in the app: Settings › About still opens the English support and privacy pages
(`Meditaring/App/SiteLinks.swift`); they could follow the app's language in a later version.

## The lasting ID for each sit (ships in 1.1)

**1.1 carries it** (decided November 20, 2026: only 1.0 is live, so 1.1 goes out with French and
Spanish, iPad and Mac, and everything merged since). It adds one field, `uuid`, to `Sit`: each sit's own ID, the same on every phone. The store now
opens through a versioned schema (`Meditaring/Model/SitSchema.swift`), and a lightweight
migration takes 1.0 stores to it. Older sits get their `uuid` on the first launch of 1.1.
Before submitting the build that carries it:

1. **Deploy the CloudKit development schema to production.** Run a development build (`just device`)
   and sit once, so `CD_uuid` exists on the `CD_Sit` record type in the development environment, then
   in the CloudKit Console deploy the development schema to production. A production build whose
   field isn't deployed doesn't sync it.
2. **The device check:** on an iPhone with 1.0 installed and real sits, install the 1.1
   build over it. Every sit is still there, each with a `uuid`, and sync still works with a second
   phone or after deleting the app and installing it again.

## Before uploading a release build

- **CloudKit schema:** deploy the development schema to production in the CloudKit Console (see the
  README's Build section). A production build against an undeployed schema syncs nothing. Deploy
  only once the 1.0 model is settled: production record types and fields can't be deleted or
  renamed afterwards, only added to. Fields added since (open-ended sits, carved words, pauses…)
  must exist in development first, so sit once in a development build with every feature in use
  before deploying.
- **Push environment:** `Meditaring.entitlements` says `aps-environment: development`; exporting
  re-signs it as `production`. `just archive` checks this and fails if it doesn't.
- **Versions:** `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` (1.3 next; 1.0 went up as build 2, 1.1 as build 3, 1.2 as build 4; each live version has a `v<version>` tag),
  read by both targets' Info.plist. Each upload needs a higher build number; a new version number
  can start again at 1. (Until November 9 the Info.plist hardcoded 1.0 (1), so raising the build in
  `project.yml` did nothing.)
- **Rsync on PATH:** Homebrew's `rsync` breaks Xcode's packaging ("Copy failed"). The recipes put
  `/usr/bin` first; when exporting from Xcode's Organizer instead, it uses the GUI's PATH and is fine.
- **Real-device checks:** the "Not yet verified" list in `docs/architecture.md`. Review runs on a real iPhone: a sit
  that plays no sound because of the silent switch, or a widget showing a seedling, reads as a bug.
- **VoiceOver pass**, before ticking VoiceOver under App Accessibility (below). With VoiceOver on, on
  the TestFlight build, check that each of these can be done without getting stuck:
  - The introduction: its pages, Skip, and Slide to begin acting as a button.
  - A sit: a tap marks a return (the sit screen lets touches through), Magic Tap pauses, and the
    paused screen's Resume and End sit; Magic Tap on the dark screen after the bell opens the summary.
  - The summary: the ring's name, returns and rating read out; rating how you feel; Carve a word and
    Undo sit from the "…"; Done.
  - Home: switching practices, choosing a length, and swiping up or down on the tree to step through
    its days.
  - Settings and their pages, Last sit, Explore this tree, Why you sit.
  - Nothing read twice, nothing decorative read aloud, every control named for what it does.

## App Store Connect

| Item | Answer or note |
| --- | --- |
| Price | Free; no Paid Apps agreement needed |
| Category | Health & Fitness; Lifestyle as secondary |
| Name, subtitle, keywords, promotional text, description, what's new | **`Design/AppStore/listing/<lang>.md`**, one file per language (en, fr, es), each field with its limit; `just listing-check` checks them. Add French and Spanish as localizations in App Store Connect and paste each language's text into its own |
| Screenshots | **`just screenshots`** makes every image, per language, into `build/app-store/<lang>`; see `Design/AppStore/README.md`. Required: iPhone with Dynamic Island, medium display (1206×2622, from the iPhone 18 Pro simulator), up to 10. Optional: iPhone Duo (outer display 1398×2034; inner 2007×2853, which `simctl` can't capture), required from April 2027 for apps built with the iOS 27.1 SDK; the larger iPhones get scaled copies. Header (3840×1646) and search results (3840×2560) images are optional and only shown on iOS 27. Lead with the tree: a sit's dark screen says little on its own. iPad: 13-inch display (2064×2752), required now the app runs on iPad; `just screenshots "" ipad` makes them. Mac: 16:10 (2880×1800); `just screenshots "" mac` makes them |
| App preview | **`just preview`** makes a 28-second video per language, `build/app-store/<lang>/preview-iphone.mp4` (886×1920, 30 fps, H.264, stereo AAC 256 kbps, with the app's own sound); see `Design/AppStore/README.md`. Optional, up to three per device size, 15 to 30 s; it plays before the screenshots, muted until tapped, and scales down to the other iPhones. Drag it into the iPhone media of each language's listing. The poster frame is the frame at 5 s unless another is chosen there, and changing it once approved takes a new version |
| App Privacy | Data Not Collected. Sits go to the person's own private CloudKit database, which the developer can't read, and to HealthKit on the device; neither reaches the developer. If review disagrees, declare Health & Fitness and User Content as collected, linked to the user, not used for tracking, for App Functionality only |
| Age rating | Answer the questionnaire; every answer is "none" or "no" (no user-generated content shared with others, no web access, no messaging, no ads). Apple's 2025 questionnaire also asks about medical or wellness topics: meditation without treatment claims is "none" there; it should come out 4+ |
| EU trader status | Required to be available in the EU (Digital Services Act). A free hobby app may qualify as non-trader; otherwise the address, phone and email given to Apple are shown on the EU product page |
| Review contact | Name, email and phone in international format; not public |
| Copyright | 2026 Sébastien Lavoie |
| App Accessibility | See below |
| AI disclosure | Not required by the guidelines. To match the website, the description in each `Design/AppStore/listing/<lang>.md` ends with a paragraph saying most of the app was written with AI |

### App Accessibility

Declare only features that work across the app's common tasks (begin a sit, mark returns, pause and
end, read the summary, change settings); declaring none is allowed, and the answers can change at
any time without a new build. Device: **iPhone** only.

| Feature | Answer | Why |
| --- | --- | --- |
| Dark Interface | **Yes** | Follows the system's Dark Mode: every colour set has a dark appearance except the launch screen's, which is night in both, the summary turns to lamplight, and a sit is a black screen |
| Reduced Motion | **Yes** | Handled throughout (`accessibilityReduceMotion`): no opening drop, sunset, tree swell or replay; night simply falls |
| VoiceOver | **After the VoiceOver pass** (above) | Built for it: labels and hints, direct touch on the sit screen, Magic Tap to pause, resume and open the summary, Slide to begin as a button, the tree adjustable a day at a time. Not yet checked on a device |
| Larger Text | No, for now | Mostly text styles, but a few fixed sizes (the intro's large line, the tree poster) and the 200% sizes are unchecked; the length row and the slider are likely to overflow |
| Sufficient Contrast | No, for now | Nothing changes with Increase Contrast, and secondary text on the wood and paper is unmeasured |
| Differentiate Without Color | No, for now | Little depends on colour alone (moods use size, practices shapes), but the setting isn't read and nothing's been checked |
| Voice Control | No, for now | Labelled buttons likely work; untried, and marking returns by voice is awkward |
| Captions | No | The spoken focus names aren't shown as text: a sit's screen stays dark |
| Audio Descriptions | No | No video |

The accessibility website link is optional. A short accessibility section on the support page
(VoiceOver, haptics-only sits, Reduce Motion) would make a good one later.

### Review notes

> Meditaring is an eyes-free meditation timer. No account or sign-in is needed.
>
> On first launch, a short introduction asks for a one-minute sit: slide "Slide to begin" to the end
> to start it, or tap "Look around first" or "Skip". Afterwards, choose a length on the home screen
> and slide to begin. During a sit the screen is dark and is one big button: a one-finger tap marks
> a "return" (noticing the mind has wandered), a double tap takes back the last return, and a
> two-finger tap pauses and offers End sit and Discard sit. When the
> phone is on silent, the app asks whether to sit with haptics only; choose Play Sound to hear the
> cues. The first sit is one minute long; after that, the "∞ open" length ends whenever you choose.
> When the bell rings, the screen stays dark until the phone is picked up or tapped, so eyes can
> stay closed.
>
> Settings is the gear at the top left of the home screen.
>
> HealthKit: the app only writes Mindful Minutes and, if mood ratings are on, State of Mind samples,
> after the user turns these on in Settings › Your sits › Apple Health. It reads nothing from HealthKit.
> Motion & Fitness: asked for only when the user turns on Settings › Fine-tuning › "Keep sounds still
> as you turn", to follow AirPods head tracking. Notifications: asked for only when a daily reminder
> is turned on.
> Background audio: the audio background mode keeps a sit's timing and cues running while the
> phone is locked, and lets AirPods and Lock Screen controls mark returns.

### Review risks

- **5.1.3(ii), health information in iCloud.** "Apps may not … store personal health information in
  iCloud." The mood ratings (`Sit.moodBefore` and `moodAfter`) are stored with each sit and mirrored
  to the private CloudKit database. They are the app's own ratings, not data read from HealthKit,
  and the guideline is aimed at HealthKit data, but a reviewer could read it broadly. If it's raised,
  the fix is to keep ratings out of the synced store (a local-only SwiftData configuration for them)
  and say so in the privacy policy.
- **Background audio (2.5.4).** The `audio` mode is used for audible content during a sit, which is
  allowed. Mention it in the review notes (above) since the engine also runs silently for a
  haptics-only sit.
- **Stub or beta wording (2.1).** Nothing in the app may say "beta" or "coming soon".

### Promotional text and description

In `Design/AppStore/listing/<lang>.md`, with the rest of each language's listing.
