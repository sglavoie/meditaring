# Meditaring tasks. Run `just` to list them.

set shell := ["bash", "-euo", "pipefail", "-c"]

project := "Meditaring.xcodeproj"
scheme := "Meditaring"
bundle_id := "com.sglavoie.meditaring"
derived := "build"
# The dev variant installs beside the real app, with its own data.
dev_bundle_id := bundle_id + ".dev"
dev_derived := "build-dev"
mac_derived := "build-mac"
# The Mac app is the iPad app built with Mac Catalyst.
mac_destination := "platform=macOS,variant=Mac Catalyst"
# A 3-minute sit in the dev variant starts this many seconds before its end, to test the finish quickly.
# Its sits stay on the device: sample history reseeded on every install must never reach iCloud.
# So it also signs without entitlements: its App IDs carry neither iCloud nor an App Group, and the
# app falls back to its own storage, so only its widget goes without the tree's picture.
dev_settings := "MEDITARING_BUNDLE_ID=" + dev_bundle_id + " MEDITARING_DISPLAY_NAME='Meditaring Dev' MEDITARING_FAST_FINISH_SECONDS=5 MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS=''"
# Signing team for device builds. Override with MEDITARING_TEAM.
team := env("MEDITARING_TEAM", "MH33GYKDAW")
# Simulator used by `build`, `test` and `sim`. Override with MEDITARING_SIMULATOR.
simulator := env("MEDITARING_SIMULATOR", "iPhone 18 Pro")

[private]
default:
    @just --list

# Regenerate the Xcode project from project.yml
gen:
    #!/usr/bin/env bash
    set -euo pipefail
    xcodegen generate --quiet
    # XcodeGen lists only the languages its catalogs already translate; add project.yml's knownRegions.
    pbx={{project}}/project.pbxproj
    found=$(perl -0ne 'print $1 if /knownRegions = \((.*?)\);/s' "$pbx" | tr -d ' \t\n' | tr ',' ' ')
    wanted=$(sed -n 's/^ *knownRegions: *\[\(.*\)\]/\1/p' project.yml | tr ',' ' ')
    [[ -n "$wanted" ]] || { echo "No knownRegions: [..] line in project.yml." >&2; exit 1; }
    regions=$(printf '%s\n' $found $wanted | LC_ALL=C sort -u | awk '{printf "\t\t\t\t%s,\n", $0}')
    REGIONS="$regions" perl -0pi -e 's/knownRegions = \(.*?\);/knownRegions = (\n$ENV{REGIONS}\n\t\t\t);/s' "$pbx"

# Compile for the simulator
build: gen
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "id=$({{just_executable()}} _sim-udid)" -derivedDataPath {{derived}} -quiet

# Run the unit tests on the simulator
test: gen
    xcodebuild test -project {{project}} -scheme {{scheme}} -destination "id=$({{just_executable()}} _sim-udid)" -derivedDataPath {{derived}} -quiet

# Build, install and launch on the simulator
sim: gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _sim-udid)
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "id=$udid" -derivedDataPath {{derived}} -quiet
    xcrun simctl bootstatus "$udid" -b >/dev/null
    open -a Simulator 2>/dev/null || echo "No Simulator app to open; the app still runs headless."
    xcrun simctl install "$udid" {{derived}}/Build/Products/Debug-iphonesimulator/Meditaring.app
    xcrun simctl launch --terminate-running-process "$udid" {{bundle_id}}

# Build, install and launch on your iPhone (first paired one, or MEDITARING_DEVICE)
device: gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _device-udid)
    echo "Building for device $udid…"
    xcodebuild build -project {{project}} -scheme {{scheme}} -configuration Debug \
        -destination "platform=iOS,id=$udid" -derivedDataPath {{derived}} \
        -allowProvisioningUpdates -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic -quiet
    xcrun devicectl device install app --device "$udid" {{derived}}/Build/Products/Debug-iphoneos/Meditaring.app
    xcrun devicectl device process launch --terminate-existing --device "$udid" {{bundle_id}} \
        || echo "Installed, but couldn't launch it. Unlock your iPhone and open Meditaring."

# Install "Meditaring Dev" on your iPhone, freshly seeded with `days` of sample history
device-dev days="2555": gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _device-udid)
    echo "Building Meditaring Dev for device $udid with {{days}} days of sample sits…"
    xcodebuild build -project {{project}} -scheme {{scheme}} -configuration Debug \
        -destination "platform=iOS,id=$udid" -derivedDataPath {{dev_derived}} \
        -allowProvisioningUpdates -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic \
        {{dev_settings}} MEDITARING_SAMPLE_DAYS={{days}} -quiet
    # Start from an empty store so it reseeds with the current generator.
    xcrun devicectl device uninstall app --device "$udid" {{dev_bundle_id}} >/dev/null 2>&1 || true
    xcrun devicectl device install app --device "$udid" {{dev_derived}}/Build/Products/Debug-iphoneos/Meditaring.app
    xcrun devicectl device process launch --terminate-existing --device "$udid" {{dev_bundle_id}} \
        || echo "Installed, but couldn't launch it. Unlock your iPhone and open Meditaring Dev."

# Install "Meditaring Dev" on the simulator, freshly seeded with `days` of sample history
sim-dev days="2555": gen
    #!/usr/bin/env bash
    set -euo pipefail
    udid=$({{just_executable()}} _sim-udid)
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "id=$udid" \
        -derivedDataPath {{dev_derived}} {{dev_settings}} MEDITARING_SAMPLE_DAYS={{days}} -quiet
    xcrun simctl bootstatus "$udid" -b >/dev/null
    open -a Simulator 2>/dev/null || echo "No Simulator app to open; the app still runs headless."
    xcrun simctl uninstall "$udid" {{dev_bundle_id}} 2>/dev/null || true
    xcrun simctl install "$udid" {{dev_derived}}/Build/Products/Debug-iphonesimulator/Meditaring.app
    xcrun simctl launch "$udid" {{dev_bundle_id}}

# Compile the Mac app (Mac Catalyst) without signing it
mac-build: gen
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "{{mac_destination}}" -derivedDataPath {{mac_derived}} CODE_SIGNING_ALLOWED=NO -quiet

# Build, sign and open the Mac app (Mac Catalyst) on this Mac; the first run registers this Mac with the team
mac: gen
    #!/usr/bin/env bash
    set -euo pipefail
    xcodebuild build -project {{project}} -scheme {{scheme}} -configuration Debug -destination "{{mac_destination}}" \
        -derivedDataPath {{mac_derived}} -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
        DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic -quiet
    open {{mac_derived}}/Build/Products/Debug-maccatalyst/Meditaring.app

# Build and open "Meditaring Dev" on this Mac, signed to run locally and seeded with `days` of sample history
mac-dev days="2555": gen
    #!/usr/bin/env bash
    set -euo pipefail
    xcodebuild build -project {{project}} -scheme {{scheme}} -destination "{{mac_destination}}" \
        -derivedDataPath {{mac_derived}}-dev MEDITARING_BUNDLE_ID={{dev_bundle_id}} MEDITARING_DISPLAY_NAME='Meditaring Dev' \
        MEDITARING_FAST_FINISH_SECONDS=5 MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS="$PWD/scripts/mac-dev.entitlements" \
        CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= \
        MEDITARING_SAMPLE_DAYS={{days}} -quiet
    # A fresh start each time, as `just sim-dev`'s reinstall gives: the sandbox keeps the history
    # and the settings in this container.
    pkill -f "{{mac_derived}}-dev/Build/Products/Debug-maccatalyst/Meditaring.app" || true
    data=~/Library/Containers/{{dev_bundle_id}}/Data/Library
    rm -rf "$data/Application Support"
    defaults delete "$data/Preferences/{{dev_bundle_id}}" 2>/dev/null || true
    open -n {{mac_derived}}-dev/Build/Products/Debug-maccatalyst/Meditaring.app

# Build, then add the strings the code shows to the String Catalogs (as building in Xcode does)
l10n-sync: build
    #!/usr/bin/env bash
    set -euo pipefail
    objects={{derived}}/Build/Intermediates.noindex/Meditaring.build/Debug-iphonesimulator
    # InfoPlist.xcstrings is left out: its strings are written by hand, as no build finds them.
    sync() {
        local target=$1; shift
        local data=()
        while IFS= read -r f; do data+=("$f"); done < <(find "$objects/$target.build" -name '*.stringsdata')
        (( ${#data[@]} )) || { echo "No strings found for $target: did the build run?" >&2; exit 1; }
        xcrun xcstringstool sync "$@" --stringsdata "${data[@]}"
    }
    sync Meditaring Meditaring/Localizable.xcstrings Meditaring/AppShortcuts.xcstrings
    sync MeditaringWidgets Widgets/Localizable.xcstrings
    for catalog in Meditaring/*.xcstrings Widgets/*.xcstrings; do
        echo "✓ $catalog: $(python3 -c 'import json, sys; print(len(json.load(open(sys.argv[1]))["strings"]))' "$catalog") strings"
    done

# List the strings still to translate, per language (or only `language`, e.g. fr); fails if any
l10n-check language="":
    scripts/l10n-check.py {{language}}

# Export a language's translations for its reviewer into build/l10n-review: a spreadsheet (<language>.csv) and Xcode's .xcloc
l10n-review language: gen
    #!/usr/bin/env bash
    set -euo pipefail
    scripts/l10n-review.py {{language}}
    # The export also writes the bundle names into both InfoPlist.xcstrings (they stay out,
    # since names aren't translated), so every catalog is put back as it was once it's done.
    saved=$(mktemp -d)
    trap 'for f in "$saved"/*; do cp "$f" "$(basename "$f" | tr "@" "/")"; done; rm -rf "$saved"' EXIT
    for f in Meditaring/*.xcstrings Widgets/*.xcstrings; do cp "$f" "$saved/${f//\//@}"; done
    xcodebuild -exportLocalizations -project {{project}} -localizationPath {{derived}}/l10n-review -exportLanguage {{language}} -quiet
    echo "✓ {{derived}}/l10n-review/{{language}}.xcloc"

# Screenshot the app in a pseudo-language or a translation into build/l10n-pseudo (pseudo: double or rtl, or fr or es; device: iphone or duo; scenes: e.g. home,plan)
l10n-pseudo pseudo="" device="" scenes="":
    scripts/l10n-pseudo.sh {{pseudo}} {{device}} {{scenes}}

# Capture and caption the App Store images into build/app-store/<lang> (lang: en, fr or es, empty for all; device: iphone or duo; scene: an id from Design/AppStore/scenes.json)
screenshots lang="" device="" scene="":
    scripts/app-store-capture.sh "{{lang}}" "{{device}}" "{{scene}}"
    scripts/app-store-compose.py {{lang}}

# Re-caption the last captures after editing captions in Design/AppStore/scenes.json, without the simulators (lang: en, fr or es; every language captured if empty)
screenshots-compose lang="":
    scripts/app-store-compose.py {{lang}}

# Record and cut the App Store preview video into build/app-store/<lang>/preview-iphone.mp4, with the app's own sound (lang: en, fr or es, empty for all)
preview lang="":
    scripts/app-store-preview.sh "{{lang}}"
    scripts/app-store-preview.py {{lang}}

# Re-cut the last preview takes after editing cuts or captions in Design/AppStore/preview.json, without the simulator (lang: en, fr or es; every language recorded if empty)
preview-compose lang="":
    scripts/app-store-preview.py {{lang}}

# Check the App Store listings in Design/AppStore/listing against App Store Connect's limits (lang: en, fr or es; all if empty)
listing-check lang="":
    scripts/app-store-listing.py {{lang}}

# Archive a release build and export it for App Store Connect into build/export, without uploading it
archive: gen
    @{{just_executable()}} _release export

# Archive a release build and upload it to App Store Connect (--bumped raises the build first)
[arg("bumped", long, value="true")]
upload bumped="false":
    #!/usr/bin/env bash
    set -euo pipefail
    # Each upload needs a higher build. Without --bumped, CURRENT_PROJECT_VERSION is raised by hand;
    # with it, it's raised by one here and committed once the upload has gone through.
    if [[ "{{bumped}}" != true ]]; then
        {{just_executable()}} gen
        exec {{just_executable()}} _release upload
    fi
    # Only project.yml goes in the bump's commit, so it must hold nothing else uncommitted.
    git diff --quiet HEAD -- project.yml || { echo "project.yml has uncommitted changes: commit or stash them first." >&2; exit 1; }
    build=$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *"\([0-9]*\)"/\1/p' project.yml)
    [[ -n "$build" ]] || { echo "No numeric CURRENT_PROJECT_VERSION in project.yml." >&2; exit 1; }
    next=$((build + 1))
    sed -i "s/^\( *CURRENT_PROJECT_VERSION: *\)\"$build\"/\1\"$next\"/" project.yml
    # A failed upload leaves the build unused, so it's put back for the next try to reuse.
    trap 'git checkout -q -- project.yml; echo "Upload failed: build put back to $build." >&2' ERR
    echo "Build $build → $next"
    # Generated after the bump, since the project takes its build number from project.yml.
    {{just_executable()}} gen
    {{just_executable()}} _release upload
    trap - ERR
    git commit -q -m "chore: bump build to $next" -- project.yml
    echo "✓ Committed the bump to build $next."

# Archive the Mac app (Mac Catalyst) and export it for App Store Connect into build/export-mac, without uploading it
mac-archive: gen
    @{{just_executable()}} _release export mac

# Archive the Mac app and upload it to App Store Connect, with the build number the iPhone and iPad app last went up with
mac-upload: gen
    @{{just_executable()}} _release upload mac

# Archives with automatic signing, then exports to `destination` ("export" or "upload"), for `platform`
# ("ios" for iPhone and iPad, "mac" for Mac Catalyst). Uses the Apple Account signed in under
# Xcode › Settings › Accounts, as `just device` does.
[private]
_release destination platform="ios":
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ "{{platform}}" == mac ]]; then
        suffix=-mac; generic="generic/platform=macOS,variant=Mac Catalyst"
    else
        suffix=; generic=generic/platform=iOS
    fi
    archive={{derived}}/Meditaring$suffix.xcarchive
    out={{derived}}/export$suffix
    options={{derived}}/ExportOptions$suffix.plist
    rm -rf "$archive" "$out"
    mkdir -p {{derived}}
    version=$(sed -n 's/^ *MARKETING_VERSION: *"\(.*\)"/\1/p' project.yml)
    build=$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *"\(.*\)"/\1/p' project.yml)
    echo "Archiving Meditaring $version ($build)…"
    xcodebuild archive -project {{project}} -scheme {{scheme}} -configuration Release \
        -destination "$generic" -archivePath "$archive" -derivedDataPath {{derived}} \
        -allowProvisioningUpdates DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic -quiet
    plutil -create xml1 "$options"
    plutil -insert method -string app-store-connect "$options"
    plutil -insert destination -string "{{destination}}" "$options"
    plutil -insert teamID -string {{team}} "$options"
    plutil -insert signingStyle -string automatic "$options"
    plutil -insert uploadSymbols -bool YES "$options"
    # project.yml stays the one place the version and build are set.
    plutil -insert manageAppVersionAndBuildNumber -bool NO "$options"
    # Packaging runs Apple's /usr/bin/rsync, which starts its other end as whatever `rsync` is first
    # on PATH; Homebrew's rejects the flags Apple's passes ("Copy failed"), so Apple's goes first.
    PATH="/usr/bin:$PATH" xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out" \
        -exportOptionsPlist "$options" -allowProvisioningUpdates -quiet
    if [[ "{{destination}}" == upload ]]; then
        echo "✓ Uploaded $version ($build). It appears in App Store Connect › TestFlight once processed."
        exit 0
    fi
    # CloudKit's silent pushes need the production environment in the build that ships.
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    if [[ "{{platform}}" == mac ]]; then
        # The Mac's package holds the app; its push entitlement goes by the macOS name.
        pkgutil --expand-full "$out"/*.pkg "$tmp/pkg"
        app=$(find "$tmp/pkg" -type d -name Meditaring.app | head -1)
        key=com.apple.developer.aps-environment; file=Meditaring.pkg
    else
        unzip -q "$out"/*.ipa -d "$tmp"
        app=$tmp/Payload/Meditaring.app
        key=aps-environment; file=Meditaring.ipa
    fi
    env=$(codesign -d --entitlements - --xml "$app" 2>/dev/null \
        | plutil -extract "$key" raw -o - - 2>/dev/null || echo missing)
    [[ "$env" == production ]] || { echo "$key is '$env', not production: don't upload this build." >&2; exit 1; }
    echo "✓ $out/$file: $version ($build), signed for distribution, push environment production."

# Render the app icon and launch screen PNGs from the SVG sources in Design/Logo
icon:
    #!/usr/bin/env bash
    set -euo pipefail
    out=Meditaring/Assets.xcassets/AppIcon.appiconset
    resvg -w 1024 -h 1024 --background "#161B15" Design/Logo/app-icon.svg "$out/AppIcon.png"
    resvg -w 1024 -h 1024 Design/Logo/app-icon-dark.svg "$out/AppIcon-Dark.png"
    resvg -w 1024 -h 1024 Design/Logo/app-icon-tinted.svg "$out/AppIcon-Tinted.png"
    # The light icon must have no alpha channel, or App Store validation rejects it.
    sips -s format jpeg -s formatOptions 100 "$out/AppIcon.png" --out "$out/AppIcon.jpg" >/dev/null
    sips -s format png "$out/AppIcon.jpg" --out "$out/AppIcon.png" >/dev/null
    rm "$out/AppIcon.jpg"
    # The Mac's own sizes, drawn with their rounded tile and shadow, since macOS doesn't mask icons.
    for size in 16 32 128 256 512; do
        resvg -w $size -h $size Design/Logo/app-icon-mac.svg "$out/AppIcon-Mac-$size.png"
        resvg -w $((size * 2)) -h $((size * 2)) Design/Logo/app-icon-mac.svg "$out/AppIcon-Mac-$size@2x.png"
    done
    # The seasons' icons, for Settings → App icon → Follow the seasons. Tinted shares the main one's.
    for season in spring summer autumn winter; do
        name="AppIcon-$(tr '[:lower:]' '[:upper:]' <<< "${season:0:1}")${season:1}"
        set_dir="Meditaring/Assets.xcassets/$name.appiconset"
        mkdir -p "$set_dir"
        resvg -w 1024 -h 1024 Design/Logo/seasons/app-icon-$season.svg "$set_dir/$name.png"
        sips -s format jpeg -s formatOptions 100 "$set_dir/$name.png" --out "$set_dir/$name.jpg" >/dev/null
        sips -s format png "$set_dir/$name.jpg" --out "$set_dir/$name.png" >/dev/null
        rm "$set_dir/$name.jpg"
        resvg -w 1024 -h 1024 Design/Logo/seasons/app-icon-$season-dark.svg "$set_dir/$name-Dark.png"
        cp "$out/AppIcon-Tinted.png" "$set_dir/$name-Tinted.png"
        # The Mac keeps the one icon, so the seasons' sets list only the iOS images.
        jq '.images |= map(select(.platform == "ios"))' "$out/Contents.json" | sed "s/AppIcon/$name/g" > "$set_dir/Contents.json"
    done
    # The launch screen's drop, the first frame of the opening ripple.
    drop=Meditaring/Assets.xcassets/LaunchDrop.imageset
    resvg -w 336 -h 336 Design/Logo/launch-drop.svg "$drop/LaunchDrop@2x.png"
    resvg -w 504 -h 504 Design/Logo/launch-drop.svg "$drop/LaunchDrop@3x.png"

# Render the app's synthesized sounds to build-sounds/NAME.wav with its own code: all, or the names or globs given ("return-*")
[positional-arguments]
sounds *names:
    scripts/sounds.sh render "$@"

# List every synthesized sound by file name, or those matching the names or globs given
[positional-arguments]
sounds-list *names:
    scripts/sounds.sh list "$@"

# Render the sounds named (or matching a glob) and play each in turn
[positional-arguments]
sound +names:
    scripts/sounds.sh play "$@"

# Render the sounds named again, then play the previous render of each and the new one, to hear a tweak
[positional-arguments]
sound-compare +names:
    scripts/sounds.sh compare "$@"

# Trim, level and bundle the spoken focus names: per language, one folder per set in Design/Voice/raw/<lang>, one file per line of lines/<lang>.txt
voice:
    #!/usr/bin/env bash
    set -euo pipefail
    lines=Design/Voice/lines
    raw=Design/Voice/raw
    out=Meditaring/Voice
    mkdir -p "$out"
    # Start clean, so a set or line removed from raw/ doesn't linger in the app.
    find "$out" -name '*.m4a' -delete
    shopt -s nullglob
    # Every language reads the same clip IDs as English, so a recording always matches a line the app asks for.
    ids=$(cut -f1 "$lines/en.txt" | sed '/^$/d' | sort)
    for file in "$lines"/*.txt; do
        lang=$(basename "$file" .txt)
        [[ "$lang" == *--* ]] && { echo "Language names can't contain '--': $lang" >&2; exit 1; }
        if [[ "$(cut -f1 "$file" | sed '/^$/d' | sort)" != "$ids" ]]; then
            echo "$file doesn't list the same clip IDs as $lines/en.txt:" >&2
            diff <(echo "$ids") <(cut -f1 "$file" | sed '/^$/d' | sort) >&2 || true
            exit 1
        fi
        sets=("$raw/$lang"/*/)
        if (( ! ${#sets[@]} )); then
            echo "✗ $lang: no recordings yet; the synthesized voice says all $(echo "$ids" | wc -l | tr -d ' ') lines"
            continue
        fi
        for dir in "${sets[@]}"; do
            set=$(basename "$dir")
            [[ "$set" == *--* ]] && { echo "Set names can't contain '--': $lang/$set" >&2; exit 1; }
            missing=()
            made=0
            while IFS=$'\t' read -r name words; do
                [[ -z "$name" ]] && continue
                src=$(find "$dir" -maxdepth 1 -name "$name.*" | head -n 1)
                if [[ -z "$src" ]]; then missing+=("$name ($words)"); continue; fi
                {{just_executable()}} _shape "$src" "$out/$lang--$set--$name.m4a" 8 8 -26
                made=$((made + 1))
            done < "$file"
            echo "✓ $lang, set $set: $made lines"
            if (( ${#missing[@]} )); then
                printf '  missing (another set, or the synthesized voice, stands in):\n'
                printf '    %s\n' "${missing[@]}"
            fi
        done
    done
    # A folder under raw/ with no lines file is a language the app can't ask for, or a set put one level too high.
    for dir in "$raw"/*/; do
        lang=$(basename "$dir")
        [[ -f "$lines/$lang.txt" ]] || echo "⚠ $raw/$lang skipped: no $lines/$lang.txt. Sets go in a language's folder, e.g. $raw/en/1/feet.wav." >&2
    done

# Trim, level and bundle the breathing sounds: one folder per set in Design/Breath/raw, takes named for their seconds: inhale-3, exhale-6, exhale-6-2, top-up
breath:
    #!/usr/bin/env bash
    set -euo pipefail
    raw=Design/Breath/raw
    out=Meditaring/Breath
    # The whole seconds a set should cover: box breathing's 2-10 s in and out (BoxTiming.breathRange),
    # and a cyclic sigh's 2-6 s in and 3-15 s out (SighTiming).
    inhales=$(seq 2 10)
    exhales=$(seq 2 15)
    mkdir -p "$out"
    # Start clean, so a set or take removed from raw/ doesn't linger in the app.
    find "$out" -name '*.m4a' -delete
    shopt -s nullglob
    sets=("$raw"/*/)
    (( ${#sets[@]} )) || { echo "No sets in $raw. Put each set's breaths in its own folder, e.g. $raw/1/inhale-3.wav." >&2; exit 1; }
    for dir in "${sets[@]}"; do
        set=$(basename "$dir")
        [[ "$set" == *--* ]] && { echo "Set names can't contain '--': $set" >&2; exit 1; }
        declare -A count=([inhale]=0 [top-up]=0 [exhale]=0)
        declare -A have=()
        warnings=()
        for src in "$dir"*; do
            name=$(basename "${src%.*}")
            if [[ ! "$name" =~ ^(inhale|top-up|exhale)(-([0-9]+)(-[0-9]+)?)?$ ]]; then
                warnings+=("skipped $(basename "$src"): name it inhale-<seconds>, exhale-<seconds> or top-up, with -2, -3… for more takes")
                continue
            fi
            kind=${BASH_REMATCH[1]}
            seconds=${BASH_REMATCH[3]}
            # A breath is soft and noise-like, so it is trimmed closer to the room's floor than a voice
            # and barely denoised: strong noise reduction would take the breath away with the hiss.
            {{just_executable()}} _shape "$src" "$out/breath-$set--$name.m4a" 4 3 -28
            count[$kind]=$(( ${count[$kind]} + 1 ))
            length=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$out/breath-$set--$name.m4a")
            if [[ "$kind" == top-up ]]; then
                # Always the same 1 s sip (SighTiming.topUp): its number counts takes, not seconds.
                if awk -v l="$length" 'BEGIN { exit !(l > 1.1) }'; then
                    warnings+=("$(printf '%s sounds for %.1f s, past the 1 s sip: it will be cut short' "$name" "$length")")
                fi
            elif [[ -n "$seconds" ]]; then
                have[$kind-$seconds]=1
                # Played as recorded, never sped up or slowed down, so the breath itself should last
                # its count: past it, it gets cut short; well short of it, the step goes quiet early.
                if awk -v l="$length" -v s="$seconds" 'BEGIN { exit !(l > s + 0.1) }'; then
                    warnings+=("$(printf '%s sounds for %.1f s, past its %s s: it will be cut short. Breathe it again, a little shorter' "$name" "$length" "$seconds")")
                elif awk -v l="$length" -v s="$seconds" 'BEGIN { exit !(l < s * 0.8) }'; then
                    warnings+=("$(printf '%s sounds for only %.1f s of its %s s: breathe it again, for the whole count' "$name" "$length" "$seconds")")
                fi
            else
                warnings+=("$(printf '%s has no seconds in its name (%.1f s): name it %s-<seconds> so the set can be checked' "$name" "$length" "$kind")")
            fi
        done
        missing_in=() missing_out=()
        for s in $inhales; do [[ -n "${have[inhale-$s]:-}" ]] || missing_in+=("$s"); done
        for s in $exhales; do [[ -n "${have[exhale-$s]:-}" ]] || missing_out+=("$s"); done
        echo "✓ set $set: ${count[inhale]} inhale, ${count[top-up]} top-up, ${count[exhale]} exhale"
        (( ${count[inhale]} && ${count[exhale]} )) || echo "  needs at least one inhale and one exhale to be used"
        (( ${count[top-up]} )) || echo "  no top-up: a cyclic sigh shortens an inhale for its second sip"
        (( ${#missing_in[@]} )) && echo "  inhales missing (s): ${missing_in[*]}"
        (( ${#missing_out[@]} )) && echo "  exhales missing (s): ${missing_out[*]}"
        for w in "${warnings[@]}"; do echo "  $w"; done
        unset count have
    done

# Trims `src`, levels it to `loudness` LUFS and writes it to `dst` as AAC. `margin` dB above the
# room's floor counts as sound; `nr` is how much noise reduction, in dB.
[private]
_shape src dst margin nr loudness:
    #!/usr/bin/env bash
    set -euo pipefail
    src="{{src}}"
    # Silence is whatever stays near this recording's own noise floor, measured on its last
    # 0.3 s: a fixed threshold would cut a soft final consonant (the t of "feet", a short burst
    # after a silent gap) in one room and keep hiss in another. Trimming looks at peaks, not
    # averages, so a burst that brief still counts as sound.
    floor=$(ffmpeg -nostdin -hide_banner -nostats -sseof -0.3 -i "$src" -af "highpass=f=80,astats=metadata=0:measure_perchannel=none:measure_overall=Peak_level" -f null - 2>&1 | sed -n 's/.*Peak level dB: *//p' | tail -n 1)
    threshold=$(awk -v f="$floor" -v m="{{margin}}" 'BEGIN { t = f + m; if (t < -65) t = -65; if (t > -35) t = -35; printf "%.1f", t }')
    noise=$(awk -v f="$floor" 'BEGIN { n = f - 6; if (n < -80) n = -80; if (n > -20) n = -20; printf "%.0f", n }')
    trim="start_periods=1:start_threshold=${threshold}dB:detection=peak:window=0.005"
    # Rumble out, a light, even noise reduction (strong settings make a voice watery), silence
    # trimmed at both ends with a little room kept, then a short fade so no clip clicks.
    shape="highpass=f=80,afftdn=nr={{nr}}:nf=$noise,silenceremove=$trim:start_silence=0.05,areverse,silenceremove=$trim:start_silence=0.15,areverse,afade=t=in:d=0.015,areverse,afade=t=in:d=0.08,areverse"
    # Two-pass loudness levelling to a quiet, even level, so every clip and every set match
    # without boosting a recording's hiss more than needed.
    target="I={{loudness}}:TP=-9:LRA=11"
    stats=$(ffmpeg -nostdin -hide_banner -nostats -i "$src" -af "$shape,loudnorm=$target:print_format=json" -f null - 2>&1 | sed -n '/^{/,/^}/p')
    level="loudnorm=$target:linear=true:measured_I=$(jq -r .input_i <<<"$stats"):measured_TP=$(jq -r .input_tp <<<"$stats"):measured_LRA=$(jq -r .input_lra <<<"$stats"):measured_thresh=$(jq -r .input_thresh <<<"$stats"):offset=$(jq -r .target_offset <<<"$stats")"
    ffmpeg -nostdin -hide_banner -loglevel error -y -i "$src" -af "$shape,$level" -ac 1 -ar 48000 -c:a aac -b:a 96k "{{dst}}"

# List paired iPhones and available simulators
devices:
    xcrun devicectl list devices
    @echo
    xcrun simctl list devices available | grep -E "^--|{{simulator}}"

# Open the project in Xcode
open: gen
    open {{project}}

# Serve the website (meditaring.sglavoie.com) locally with the Workers runtime
website:
    cd website && npx -y wrangler@4.149.0 dev

# Publish the website to meditaring.sglavoie.com (pushing website/ to main does this too)
website-deploy:
    scripts/check-website.sh
    cd website && npx -y wrangler@4.149.0 deploy

# Remove build output and the generated project
clean:
    rm -rf {{derived}} {{dev_derived}} {{mac_derived}} {{mac_derived}}-dev build-sounds {{project}}

[private]
_sim-udid:
    #!/usr/bin/env bash
    set -euo pipefail
    # Prefer a booted simulator with that name, then the one on the newest iOS.
    udid=$(xcrun simctl list devices available -j | jq -r --arg name "{{simulator}}" '
        [.devices | to_entries[] | select(.key | test("iOS")) | .key as $rt
         | .value[] | select(.name == $name) | {udid, state, rt: $rt}] as $all
        | ($all | map(select(.state == "Booted"))) + ($all | sort_by(.rt) | reverse)
        | first | .udid // empty')
    [[ -n "$udid" ]] || { echo "No available simulator named \"{{simulator}}\". Set MEDITARING_SIMULATOR." >&2; exit 1; }
    echo "$udid"

[private]
_device-udid:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -n "${MEDITARING_DEVICE:-}" ]]; then echo "$MEDITARING_DEVICE"; exit 0; fi
    json=$(mktemp)
    trap 'rm -f "$json"' EXIT
    xcrun devicectl list devices --json-output "$json" >/dev/null
    udid=$(jq -r '[.result.devices[]
        | select(.hardwareProperties.reality == "physical"
                 and .hardwareProperties.platform == "iOS"
                 and .connectionProperties.pairingState == "paired")]
        | first | .hardwareProperties.udid // empty' "$json")
    [[ -n "$udid" ]] || { echo "No paired iPhone found. Connect it by cable or Wi-Fi, unlock it, and trust this Mac." >&2; exit 1; }
    echo "$udid"
