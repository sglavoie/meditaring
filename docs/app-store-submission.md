# App Store submission

**Written November 7, 2026.** What Apple asks for before Meditaring can be accepted on the App Store,
what is already done, and what is left. Apple's rules change: re-read the
[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) and the
[App Privacy details](https://developer.apple.com/app-store/app-privacy-details/) before submitting.

## Summary

- **The website is ready to deploy.** `website/` holds the home page, privacy policy and support page
  for `meditaring.sglavoie.com`, served by Cloudflare as Launchgrid's is. `just website` previews
  it, `just website-deploy` publishes it, and a push to `main` that touches `website/` does too.
- **The app links to both pages** from Settings › About, and ships a privacy manifest.
- **Deployed November 7, 2026**, but Cloudflare Access (Zero Trust) puts every new `*.sglavoie.com`
  host behind a login. Give `meditaring.sglavoie.com` the same public bypass `launchgrid.sglavoie.com`
  has, then check that `curl -I https://meditaring.sglavoie.com/` answers 200, not 302: App Review
  can't sign in to Access.
- **Before entering the URLs:** create the `meditaring@sglavoie.com` address (the domain's mail is on
  iCloud+, so add it under Custom Email Domain), add the `meditaring.sglavoie.com` custom domain
  to the Worker on first deploy, and check that the support address receives mail.
- The rest is App Store Connect paperwork and two release checks (CloudKit and push environments).

## URLs for App Store Connect

| Field | URL | Required |
| --- | --- | --- |
| Privacy Policy URL | `https://meditaring.sglavoie.com/privacy/` | Yes, for every app (5.1.1(i)), and HealthKit apps must have one (5.1.3) |
| Support URL | `https://meditaring.sglavoie.com/support/` | Yes; must lead to real contact information (1.5) |
| Marketing URL | `https://meditaring.sglavoie.com/` | No |

Guideline 2.1(a) rejects "empty websites and other temporary content", so deploy the site before
entering these. Once the app is approved, replace "Coming soon to the App Store" (the hero badge and
"Get Meditaring") with the App Store link, using Apple's official badge from the
[marketing resources](https://developer.apple.com/app-store/marketing/guidelines/). The repository
is private, so unlike Launchgrid the site has no source-code links and support is by email.

## What's done in the app

| Requirement | Change |
| --- | --- |
| Privacy policy linked **inside the app** (5.1.1(i)) and an easy way to contact the developer (1.5) | Settings › About: "Support" and "Privacy Policy" (`Views/SettingsView.swift`, `App/SiteLinks.swift`), with the version and build in the footer, which the support page asks people to quote |
| Privacy manifest | `Meditaring/PrivacyInfo.xcprivacy` and `Widgets/PrivacyInfo.xcprivacy`: no tracking, no collected data; user defaults for the app's own settings (`CA92.1`) and the App Group shared with the widgets (`1C8F.1`). No other required-reason API is used (no file timestamps, boot time, disk space or keyboard lists) |
| Export compliance | `ITSAppUsesNonExemptEncryption = false` in `project.yml` |
| HealthKit purpose string | `NSHealthUpdateUsageDescription` is set. The app reads nothing (`read: []`), so no `NSHealthShareUsageDescription` is needed |
| HealthKit visible in the UI (2.5.1) | Settings › Apple Health, off until turned on |
| No medical claims (1.4.1) | The app, the guide's Take care notes and the website make none. Keep it that way in the description |

## Before uploading a release build

- **CloudKit schema:** deploy the development schema to production in the CloudKit Console (see the
  README's Build section). A production build against an undeployed schema syncs nothing.
- **Push environment:** `Meditaring.entitlements` says `aps-environment: development`. Archive with
  automatic signing and check that the exported app's entitlements say `production`
  (`codesign -d --entitlements - Meditaring.app`).
- **Versions:** `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` (0.1.0, build 1).
  Each upload needs a higher build number.
- **Real-device checks:** the README's "Not yet verified" list. Review runs on a real iPhone: a sit
  that plays no sound because of the silent switch, or a widget showing a seedling, reads as a bug.

## App Store Connect

| Item | Answer or note |
| --- | --- |
| Price | Free; no Paid Apps agreement needed |
| Category | Health & Fitness; Lifestyle as secondary |
| Name and subtitle | 30 characters each. For example, "Meditaring" and "Eyes-free meditation, by ear" |
| Keywords | 100 characters: meditation,mindfulness,breathing,breathwork,cyclic sigh,box breathing,body scan,timer,calm |
| Screenshots | iPhone 6.9" (1320×2868 or 1290×2796) is required; up to 10. Show a sit, the tree, the summary, a practice page, Settings. `MEDITARING_DEBUG_*` variables (README) can stage them on the simulator, in the Parallels VM once it has Xcode |
| App Privacy | Data Not Collected. Sits go to the person's own private CloudKit database, which the developer can't read, and to HealthKit on the device; neither reaches the developer. If review disagrees, declare Health & Fitness and User Content as collected, linked to the user, not used for tracking, for App Functionality only |
| Age rating | Answer the questionnaire; every answer is "none" |
| EU trader status | Required to be available in the EU (Digital Services Act). A free hobby app may qualify as non-trader; otherwise the address, phone and email given to Apple are shown on the EU product page |
| Review contact | Name, email and phone in international format; not public |
| Copyright | 2026 Sébastien Lavoie |
| AI disclosure | Not required by the guidelines. To match the website, end the description with the paragraph below |

### Review notes

> Meditaring is an eyes-free meditation timer. Choose a length on the home screen and slide to
> begin. During a sit the screen is dark and is one big button: a one-finger tap marks a "return"
> (noticing the mind has wandered), a two-finger tap pauses. When the phone is on silent, the app
> asks whether to sit with haptics only; choose Play Sound to hear the cues. To see the end of a sit
> quickly, choose the shortest length. No account or sign-in is needed.
>
> HealthKit: the app only writes Mindful Minutes and, if mood ratings are on, State of Mind samples,
> after the user turns these on in Settings › Apple Health. It reads nothing from HealthKit.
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

Plain text: App Store Connect shows no Markdown. No medical claims: avoid "reduces stress",
"treats anxiety", "improves sleep".

Promotional text (170 max):

```
Meditate with your eyes closed. Sound and gentle taps carry the breath, a tap marks each return, and every sit grows a ring on your tree.
```

Description:

```
Meditaring is an eyes-free meditation companion. Sound and gentle taps carry each breath, so your eyes can stay closed and the screen can stay dark. When you notice your mind has wandered, tap anywhere to mark a return. Noticing is the practice: a return is a success, never a mistake.

Every sit grows a ring on your tree. Wide rings for long sits, thin ones for short. After four weeks, rings settle into the heartwood. Missed days leave only a thin dormant line: the tree never withers.

SIX PRACTICES
• Natural breath
• Cyclic sigh: a nasal inhale, a short top-up, then a long exhale
• Box breathing, at counts you choose
• Body scan, guided part by part by a soft voice
• Loving-kindness
• Open awareness

EYES-FREE
• Tones and haptics pace the breath, or haptics alone
• Tap anywhere to mark a return, or press your AirPods or the Lock Screen control
• Lay the phone face down to sit in silence
• Two-finger tap to pause
• A bell each minute, background noise, tones or singing bowls, all synthesized on your iPhone

GENTLE BY DESIGN
• A four-week starting plan that moves on with the days you sit
• One line on why you sit, in your own words, that comes back now and then
• Carve a word in a ring
• A daily reminder that never scolds

AROUND YOUR IPHONE
• Widgets, a Live Activity, Control Center and Siri
• Works with Apple Health: save sits as Mindful Minutes and ratings as State of Mind, if you choose
• Sits kept in your own private iCloud

No account, no ads, no tracking, no purchases. Meditaring is not a medical device and makes no medical claims.

Most of Meditaring was written with AI (Claude, by Anthropic). The app contains no AI features.
```
