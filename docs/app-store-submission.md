# App Store release checklist

## Before upload

- [ ] Compare changes since the last live tag (`v<version>`). Set `MARKETING_VERSION` in
  [project.yml](../project.yml) and update **What's new** in the [English](../Design/AppStore/listing/en.md),
  [French](../Design/AppStore/listing/fr.md) and [Spanish](../Design/AppStore/listing/es.md) listings.
- [ ] Run `just test`, `just l10n-check` and `just listing-check`. Commit the release changes.
  The upload requires a clean `project.yml`.
- [ ] **If the synced model changed**, run `just device` and exercise each new field.
  In CloudKit Console, verify the development schema for `iCloud.com.sglavoie.meditaring`
  and deploy it to production **before TestFlight**. Check names carefully. Production fields
  cannot be renamed or deleted.
- [ ] If the UI changed, refresh affected [screenshots and previews](../Design/AppStore/README.md)
  with `just screenshots` and `just preview`. If the website changed, run
  `scripts/check-website.sh` and deploy via `main` or `just website-deploy`.

## Upload and test

- [ ] Run `just upload --bumped` for iPhone and iPad. It increments `CURRENT_PROJECT_VERSION`
  and commits the bump after upload. Then run `just mac-upload` to reuse that build number.
- [ ] Install the TestFlight build over the live app. Verify existing sits and sync with a
  second device. Test a sit through the summary, then check changed features against the
  [iPhone](architecture.md#not-yet-verified-needs-a-real-device) and
  [iPad and Mac](ipad-and-mac.md#not-yet-verified) device lists.
- [ ] Have native speakers check new translations in context. Before declaring VoiceOver
  support, use it through setup, a sit, pause and resume, the summary and Settings.

## Submit and release

- [ ] In App Store Connect › Meditaring, create the same version for iOS and macOS.
  Select each platform's build. For each language, paste **What's new** and any changed
  listing text. Upload refreshed media from `build/app-store/<lang>/`.
- [ ] Verify the [listing URLs](#listing-urls) open without signing in and
  `meditaring@sglavoie.com` receives mail. Check the review contact and [review notes](#review-notes).
- [ ] If permissions or data use changed, reconcile App Privacy, privacy manifests and the
  privacy policy with the build. Update age rating and accessibility answers as needed.
- [ ] Choose **manual release** for both platforms. **Add for Review**, then submit both
  for review. Once approved, release both.
- [ ] When live, tag the uploaded commit with `git tag v<version> <commit>` and
  `git push origin v<version>`.

## Listing URLs

| Language | Privacy policy | Support | Marketing |
| --- | --- | --- | --- |
| English | https://meditaring.sglavoie.com/privacy/ | https://meditaring.sglavoie.com/support/ | https://meditaring.sglavoie.com/ |
| French | https://meditaring.sglavoie.com/fr/privacy/ | https://meditaring.sglavoie.com/fr/support/ | https://meditaring.sglavoie.com/fr/ |
| Spanish | https://meditaring.sglavoie.com/es/privacy/ | https://meditaring.sglavoie.com/es/support/ | https://meditaring.sglavoie.com/es/ |

## Review notes

> Meditaring is an eyes-free meditation timer. No sign-in is needed. In the introduction,
> slide to begin a one-minute sit. If the iPhone is on silent, choose Play Sound to hear cues.
>
> The screen dims by design. Tap anywhere to mark a return, double-tap to undo, or tap
> with two fingers to pause or end the sit. On Mac, click to mark a return and press Esc
> to pause. After the bell, tap or click to see the summary.
>
> Background audio keeps cues playing while the phone is locked. AirPods and Lock Screen
> controls can mark returns. Motion access enables optional AirPods head tracking.
> Notifications are for daily reminders.
>
> On iPhone and iPad, Settings › Your sits › Apple Health lets users save Mindful Minutes
> and optional State of Mind ratings. Meditaring reads no HealthKit data.
