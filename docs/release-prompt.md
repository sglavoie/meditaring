# Release prompt

Paste everything below the line into an LLM session (Claude Code in this repo works best, since it
can run the commands). Fill in the two blanks first, or leave them empty and it will ask.

---

I want to release a new version of Meditaring (iOS, iPadOS and Mac Catalyst; one App Store record)
to the App Store. Walk me through it from start to finish. You do the repository work; App Store
Connect, the CloudKit Console and anything that needs my Apple ID or a real device are my steps, so
give me those as a checklist, with what to click and what to paste.

- Version I'm releasing (leave empty to have you propose one): ____
- Last version live on the App Store (leave empty to have you work it out): ____

## Read first

1. `docs/app-store-submission.md`, all of it: the order of work, "Before uploading a release
   build", the CloudKit schema rules and the App Store Connect table. It wins over anything here.
2. `docs/ipad-and-mac.md` (the macOS version is submitted next to the iOS one).
3. `docs/localization.md` and `docs/localization-style.md` (English, French and Spanish; *tu*/*tú*).
4. `Design/AppStore/listing/en.md`, `fr.md`, `es.md`, and `Design/AppStore/README.md`.
5. `justfile`: `upload`, `mac-upload`, `archive`, `listing-check`, `l10n-check`, `screenshots`,
   `preview`, `test`.

## 1. Work out what changed

- Find the last released commit: the git tag `v<last version>` if it exists. If there is no tag,
  look for the `chore: bump build to N` commit of the build that went live and confirm it with me.
- List every commit since then (`git log --oneline <base>..HEAD`) and read the diffs of the
  `feat:` and `fix:` ones. Group them into what a person using the app would notice. Leave out
  refactors, tests, docs, tooling and build chores.
- Propose the version number from `MARKETING_VERSION` in `project.yml`: a minor bump (1.1 → 1.2) for
  new features, a patch (1.1.1) for fixes only. If `MARKETING_VERSION` was already raised but that
  version never went live, keep it. The build number (`CURRENT_PROJECT_VERSION`) only has to go up;
  `just upload --bumped` does that.

## 2. Flag what needs care before upload

Tell me plainly, yes or no, for each:

- **CloudKit schema:** did the SwiftData model change since the base (`Meditaring/Model/`,
  `SitSchema.swift`, any new stored property)? If yes, I must run a development build, use the new
  feature once, then deploy the development schema to production in the CloudKit Console *before*
  submitting. Production fields can't be deleted or renamed later, so check the names with me first.
- **Migration:** does a store from the live version open in the new one? If the schema changed,
  give me the device check: install the new build over the live one with real sits on it.
- **New strings:** run `just l10n-check`. Any string missing in French or Spanish blocks the release;
  list them and propose translations following `docs/localization-style.md`, marked for my native
  reviewers.
- **New permissions, entitlements, capabilities or data use:** anything that changes App Privacy,
  the privacy manifest, the age rating or the review notes.
- **Screenshots and preview:** did anything they show change visibly? If yes, `just screenshots`
  (and `just preview`) need re-running for every language and device; if not, say the old ones stay.
- **Website:** does `website/` need an update (features listed, privacy policy)?

## 3. Write "What's new"

Write the "What's new" text for each language and put it in the `## What's new (4000)` section of
`Design/AppStore/listing/en.md`, `fr.md` and `es.md`. Replace the old text and update the note
above the block to name the new version.

- Plain text, no Markdown; App Store Connect shows it as typed. Short: two to five lines, or a
  short sentence plus a few `•` bullets when there are several changes. Lead with what someone
  will notice most.
- Talk about what the person can now do, in the listing's existing voice: calm and concrete, no
  hype, no exclamation marks, no medical claims (`Design/PRINCIPLES.md`). Fixes go in one line
  ("Fixes a tap that could pause a sit") or under "Smaller fixes" without detail.
- French and Spanish are written in their own words, not translated word for word, with *tu*/*tú*
  and the app's own terms from the catalogs (a sit, a return, the tree, a ring).
- Check whether the promotional text or description now says something untrue, or misses a big
  new feature; propose edits if so (promotional text can change without a new version).
- Run `just listing-check`.

Show me the three texts before moving on.

## 4. Get the build ready

- Run `just test` here (never on my MacBook; use a Parallels VM if a step could steal focus).
- Run `just l10n-check`, `just listing-check` and, if the website changed, `scripts/check-website.sh`.
- Set `MARKETING_VERSION` in `project.yml` if it changes, and commit the repository changes
  (Conventional Commits).
- Then tell me to run `just upload --bumped` (iOS and iPad) and `just mac-upload` (Mac), or run them
  yourself if I say so. Both need my signing; `upload --bumped` raises the build and commits it once
  the upload succeeds.

## 5. My checklist in App Store Connect

Give me a numbered checklist for this specific release, with only the steps that apply:

1. CloudKit Console schema deploy, if needed (before anything else).
2. TestFlight: install the build on my iPhone and walk through what changed, plus the
   "Not yet verified" list in `docs/architecture.md` if anything there is touched. Give the build to
   my French and Spanish testers if there are new strings.
3. App Store Connect › the app › **+ Version** (iOS) with the new number, and the same on the macOS
   platform.
4. For each language (English, French, Spanish) on the version page: paste "What's new"; paste any
   changed promotional text, description or keywords; upload new screenshots from
   `build/app-store/<lang>` if they changed.
5. Pick the build on each platform's version page.
6. Review notes: update them if a new feature needs explaining to App Review
   (`docs/app-store-submission.md`, "Review notes").
7. App Privacy and age rating: only if section 2 flagged a change.
8. **Add for Review**, with a **manual release**; submit iOS and macOS together.
9. Once approved: release it, then tell me so you can tag the commit.

## 6. After the release goes live

- Tag the released commit: `git tag v<version> <commit>` and `git push origin v<version>`, so the
  next release knows where to start.
- Update `docs/app-store-submission.md` where it names the current or next version, and note
  anything that surprised us during this release so the next one goes smoother.

Stop and ask me whenever a step is mine, or when a choice (version number, schema field names,
wording) isn't obvious from the repository.
