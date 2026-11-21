#!/usr/bin/env bash
# Records the take for the App Store preview video described in Design/AppStore/preview.json, in
# each language, on the iPhone simulator kept for screenshots, booted headless (Simulator.app never
# opens), into build/preview-takes/<lang>/iphone/:
#
#   screen.mov     the simulator's screen, from just before the app is launched
#   soundtrack/    everything the app played, kept by the app itself (App/../DebugSoundtrack.swift)
#   timing.json    when the recording started and when the app was launched, in wall-clock seconds
#
# `just preview` runs this, then scripts/app-store-preview.py, which cuts, captions and mixes it.
#
#   scripts/app-store-preview.sh       every language
#   scripts/app-store-preview.sh fr    one language: en, fr or es
#
# The app is the screenshots' Debug variant (its own bundle ID, no iCloud, seven years of sample
# sits), optimized, started muted with MEDITARING_DEBUG_SOUNDTRACK, so the Mac stays quiet while the
# app writes down what it would have played: a simulator's sound can't be recorded from outside.
set -euo pipefail
cd "$(dirname "$0")/.."

only_lang=${1:-}
story=Design/AppStore/preview.json
out=build/preview-takes
# Its own build, optimized as a release is: unoptimized, the opening ripple's sound is synthesized
# too slowly to land with its drop, and the animations stutter. The debug hooks are still there.
derived=build-preview
bundle=com.sglavoie.meditaring.shots
app=$derived/Build/Products/Debug-iphonesimulator/Meditaring.app
device_type=iPhone-18-Pro

# language|locale, as in scripts/app-store-capture.sh.
languages=(
    "en|en_US"
    "fr|fr_FR"
    "es|es_ES"
)
langs=()
for entry in "${languages[@]}"; do
    [[ -z "$only_lang" || "${entry%%|*}" == "$only_lang" ]] && langs+=("$entry")
done
(( ${#langs[@]} )) || { echo "No language named '$only_lang': en, fr or es." >&2; exit 1; }

xcodegen generate --quiet
echo "Building the preview variant…"
xcodebuild build -project Meditaring.xcodeproj -scheme Meditaring \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    MEDITARING_BUNDLE_ID=$bundle MEDITARING_DISPLAY_NAME=Meditaring \
    MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS='' MEDITARING_SAMPLE_DAYS=2555 \
    SWIFT_OPTIMIZATION_LEVEL=-O -quiet

# The simulator kept for screenshots, created on first use, as scripts/app-store-capture.sh does.
name="Meditaring Shots ${device_type//-/ }"
udid=$(xcrun simctl list devices -j | jq -r --arg n "$name" '[.devices[][] | select(.name == $n)][0].udid // empty')
if [[ -z "$udid" ]]; then
    runtime=$(xcrun simctl list runtimes -j | jq -r --arg t "com.apple.CoreSimulator.SimDeviceType.$device_type" '
        [.runtimes[] | select(.isAvailable) | select(any(.supportedDeviceTypes[]?; .identifier == $t))]
        | last | .identifier // empty')
    [[ -n "$runtime" ]] || { echo "No runtime for $device_type: install it in Xcode › Settings › Components." >&2; exit 1; }
    udid=$(xcrun simctl create "$name" "com.apple.CoreSimulator.SimDeviceType.$device_type" "$runtime")
fi

recorder=
cleanup() {
    [[ -n "$recorder" ]] && kill -INT "$recorder" 2>/dev/null || true
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    xcrun simctl status_bar "$udid" clear 2>/dev/null || true
    xcrun simctl shutdown "$udid" 2>/dev/null || true
}
trap cleanup EXIT

echo "▸ iphone ($device_type)"
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
xcrun simctl ui "$udid" appearance "$(jq -r '.take.appearance // "light"' "$story")"

now() { python3 -c 'import time; print(f"{time.time():.4f}")'; }

for entry in "${langs[@]}"; do
    IFS='|' read -r lang locale <<< "$entry"
    dir=$out/$lang/iphone
    echo "  $lang"
    rm -rf "$dir"
    mkdir -p "$dir"

    # A fresh install each time, so the sample sits are the same in every take: launched once to
    # seed them, then told the introduction, the hints and this year's rings have all been seen.
    xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
    xcrun simctl install "$udid" "$app"
    xcrun simctl launch "$udid" $bundle >/dev/null
    sleep 15
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    xcrun simctl spawn "$udid" defaults write $bundle introSeen -bool YES
    xcrun simctl spawn "$udid" defaults write $bundle yearsCelebrated -int 99
    xcrun simctl spawn "$udid" defaults write $bundle treeHintsSeen -string "tapRing,replay,explore"
    while IFS=$'\t' read -r key type value; do
        xcrun simctl spawn "$udid" defaults write $bundle "$key" "-$type" "$value"
    done < <(jq -r '.take.defaults // {} | to_entries[]
        | [.key, (if (.value | type) == "boolean" then "bool" elif (.value | type) == "number" then "int" else "string" end), (.value | tostring)]
        | @tsv' "$story")

    vars=(SIMCTL_CHILD_MEDITARING_DEBUG_MUTE=1 SIMCTL_CHILD_MEDITARING_DEBUG_SOUNDTRACK=1)
    while IFS= read -r line; do vars+=("SIMCTL_CHILD_$line"); done \
        < <(jq -r '.take.env // {} | to_entries[] | "\(.key)=\(.value)"' "$story")
    seconds=$(jq -r '.take.seconds' "$story")

    # The recording starts first, and its start is taken from the moment it says so.
    log=$dir/recorder.log
    xcrun simctl io "$udid" recordVideo --codec=h264 --force "$dir/screen.mov" > "$log" 2>&1 &
    recorder=$!
    until grep -q "Recording started" "$log" 2>/dev/null; do
        kill -0 "$recorder" 2>/dev/null || { cat "$log" >&2; exit 1; }
        sleep 0.05
    done
    recording=$(now)
    sleep 1
    launched=$(now)
    env "${vars[@]}" xcrun simctl launch "$udid" $bundle \
        -AppleLanguages "($lang)" -AppleLocale "$locale" >/dev/null
    echo "    recording ${seconds}s"
    sleep "$seconds"
    kill -INT "$recorder"
    wait "$recorder" 2>/dev/null || true
    recorder=

    container=$(xcrun simctl get_app_container "$udid" $bundle data)
    cp -R "$container/tmp/soundtrack" "$dir/soundtrack"
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    printf '{"recording": %s, "launched": %s}\n' "$recording" "$launched" > "$dir/timing.json"
done
echo "✓ Preview takes in $out"
