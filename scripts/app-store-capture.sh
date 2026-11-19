#!/usr/bin/env bash
# Captures the App Store screenshots listed in Design/AppStore/scenes.json, on simulators of their
# own, booted headless (Simulator.app never opens), into build/app-store/raw/<lang>/<device>/<scene>.png.
# The app is launched in each language (-AppleLanguages, -AppleLocale); the simulator's own
# language is left alone. `just screenshots` runs this, then scripts/app-store-compose.py.
#
#   scripts/app-store-capture.sh                     every language, every device, every scene
#   scripts/app-store-capture.sh fr                  one language: en, fr or es
#   scripts/app-store-capture.sh fr iphone           one language on one device: iphone, duo, ipad or mac
#   scripts/app-store-capture.sh fr iphone summary   one scene
#   scripts/app-store-capture.sh "" iphone           every language on one device
#
# The app is a Debug build with its own bundle ID, no iCloud and seven years of sample sits, so the
# MEDITARING_DEBUG_* hooks can stage each scene and nothing reaches a real store.
#
# The Mac's are taken from the Mac Catalyst build on this Mac, launched in the background (it never
# takes focus) and muted, each scene saving its own window (App/DebugMacCapture.swift), since a
# window can't be captured from outside without Screen Recording.
set -euo pipefail
cd "$(dirname "$0")/.."

only_lang=${1:-}
only_device=${2:-}
only_scene=${3:-}
scenes=Design/AppStore/scenes.json
out=build/app-store/raw
derived=build-shots
bundle=com.sglavoie.meditaring.shots
app=$derived/Build/Products/Debug-iphonesimulator/Meditaring.app

# language|locale, one for each listing in Design/AppStore/listing.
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

# name|device type|display to capture. The Duo is captured folded, on its outer display (LCD):
# simctl can't unfold it, so its inner display (LCD-1, 2007×2853) stays black. The 13-inch iPad
# gives the 2064×2752 that App Store Connect asks of every iPad app; smaller iPads get scaled copies.
devices=(
    "iphone|iPhone-18-Pro|LCD"
    "duo|iPhone-Duo|LCD"
    "ipad|iPad-Pro-13-inch-M5-12GB|LCD"
    "mac|Mac Catalyst|"
)
# The Mac's window, in its points: wide enough for a landscape page, framed by app-store-compose.py
# on a 2880×1800 canvas.
mac_window=1000x700

xcodegen generate --quiet
wants_ios=0
for entry in "${devices[@]}"; do
    key=${entry%%|*}
    if [[ "$key" != mac && ( -z "$only_device" || "$key" == "$only_device" ) ]]; then wants_ios=1; fi
done
if (( wants_ios )); then
echo "Building the screenshot variant…"
xcodebuild build -project Meditaring.xcodeproj -scheme Meditaring \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    MEDITARING_BUNDLE_ID=$bundle MEDITARING_DISPLAY_NAME=Meditaring \
    MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS='' MEDITARING_SAMPLE_DAYS=2555 -quiet
fi

# The newest available runtime that runs this device type.
runtime_for() {
    xcrun simctl list runtimes -j | jq -r --arg t "com.apple.CoreSimulator.SimDeviceType.$1" '
        [.runtimes[] | select(.isAvailable) | select(any(.supportedDeviceTypes[]?; .identifier == $t))]
        | last | .identifier // empty'
}

# The simulator kept for screenshots on this device type, created on first use.
simulator_for() {
    local name="Meditaring Shots ${1//-/ }" udid runtime
    udid=$(xcrun simctl list devices -j | jq -r --arg n "$name" '[.devices[][] | select(.name == $n)][0].udid // empty')
    if [[ -z "$udid" ]]; then
        runtime=$(runtime_for "$1")
        [[ -n "$runtime" ]] || { echo "No runtime for $1: install it in Xcode › Settings › Components." >&2; exit 1; }
        udid=$(xcrun simctl create "$name" "com.apple.CoreSimulator.SimDeviceType.$1" "$runtime")
    fi
    echo "$udid"
}

capture_device() {
    local key=$1 type=$2 display=$3 udid
    udid=$(simulator_for "$type")
    echo "▸ $key ($type)"
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    booted+=("$udid")
    xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
        --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100

    # A fresh install seeds the sample sits in the background on its first launch, after the
    # introduction has already been decided on, so it's launched once to seed, then told the
    # introduction, the tree's hints and this year's rings have all been seen.
    xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
    xcrun simctl install "$udid" "$app"
    xcrun simctl launch "$udid" $bundle >/dev/null
    sleep 15
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    xcrun simctl spawn "$udid" defaults write $bundle introSeen -bool YES
    xcrun simctl spawn "$udid" defaults write $bundle yearsCelebrated -int 99
    xcrun simctl spawn "$udid" defaults write $bundle treeHintsSeen -string "tapRing,replay,explore"

    local count i id wait appearance lang locale entry
    count=$(jq '.scenes | length' "$scenes")
    for entry in "${langs[@]}"; do
        IFS='|' read -r lang locale <<< "$entry"
        echo "  $lang"
        mkdir -p "$out/$lang/$key"
        for ((i = 0; i < count; i++)); do
            id=$(jq -r ".scenes[$i].id" "$scenes")
            [[ -z "$only_scene" || "$id" == "$only_scene" ]] || continue
            wait=$(jq -r ".scenes[$i].wait" "$scenes")
            appearance=$(jq -r ".scenes[$i].appearance // \"light\"" "$scenes")
            local vars=()
            while IFS= read -r line; do vars+=("SIMCTL_CHILD_$line"); done \
                < <(jq -r ".scenes[$i].env // {} | to_entries[] | \"\(.key)=\(.value)\"" "$scenes")
            echo "    $id (${wait}s)"
            xcrun simctl ui "$udid" appearance "$appearance"
            xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
            env ${vars[@]+"${vars[@]}"} xcrun simctl launch "$udid" $bundle \
                -AppleLanguages "($lang)" -AppleLocale "$locale" >/dev/null
            sleep "$wait"
            xcrun simctl io "$udid" screenshot --display="$display" "$out/$lang/$key/$id.png" >/dev/null 2>&1
            xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
        done
    done
}

# The scenes on the Mac: the same hooks, through `open --env`, with the window sized and saved by the
# app itself. Its data lives in the sandbox container of the screenshot bundle ID, so it's reset there.
capture_mac() {
    mac_derived=$derived-mac
    echo "▸ mac (Mac Catalyst)"
    echo "  Building…"
    xcodebuild build -project Meditaring.xcodeproj -scheme Meditaring \
        -destination 'platform=macOS,variant=Mac Catalyst' -derivedDataPath "$mac_derived" \
        MEDITARING_BUNDLE_ID=$bundle MEDITARING_DISPLAY_NAME=Meditaring MEDITARING_CLOUDKIT_CONTAINER='' \
        MEDITARING_SAMPLE_DAYS=2555 CODE_SIGN_ENTITLEMENTS="$PWD/scripts/mac-dev.entitlements" \
        CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= -quiet
    local mac_app=$PWD/$mac_derived/Build/Products/Debug-maccatalyst/Meditaring.app
    local data=~/Library/Containers/$bundle/Data
    local prefs=$data/Library/Preferences/$bundle snapshot=$data/tmp/snapshot.png
    quit_mac() { pkill -f "$mac_derived/Build/Products/Debug-maccatalyst/Meditaring.app" 2>/dev/null || true; sleep 1; }
    mac_running=quit_mac

    # Seeded on a first launch, then told everything's been seen, as on the simulators.
    quit_mac
    rm -rf "$data/Library/Application Support"
    defaults delete "$prefs" 2>/dev/null || true
    open -g -n --env MEDITARING_DEBUG_MUTE=1 "$mac_app"
    sleep 15
    quit_mac
    defaults write "$prefs" introSeen -bool YES
    defaults write "$prefs" yearsCelebrated -int 99
    defaults write "$prefs" treeHintsSeen -string "tapRing,replay,explore"

    local count i id wait appearance lang locale entry deadline
    count=$(jq '.scenes | length' "$scenes")
    for entry in "${langs[@]}"; do
        IFS='|' read -r lang locale <<< "$entry"
        echo "  $lang"
        mkdir -p "$out/$lang/mac"
        for ((i = 0; i < count; i++)); do
            id=$(jq -r ".scenes[$i].id" "$scenes")
            [[ -z "$only_scene" || "$id" == "$only_scene" ]] || continue
            wait=$(jq -r ".scenes[$i].wait" "$scenes")
            appearance=$(jq -r ".scenes[$i].appearance // \"light\"" "$scenes")
            local envs=(--env MEDITARING_DEBUG_MUTE=1 --env "MEDITARING_DEBUG_WINDOW=$mac_window"
                        --env "MEDITARING_DEBUG_APPEARANCE=$appearance" --env "MEDITARING_DEBUG_SNAPSHOT=$wait")
            while IFS= read -r line; do envs+=(--env "$line"); done \
                < <(jq -r ".scenes[$i].env // {} | to_entries[] | \"\(.key)=\(.value)\"" "$scenes")
            echo "    $id (${wait}s)"
            rm -f "$snapshot"
            open -g -n "${envs[@]}" "$mac_app" --args -AppleLanguages "($lang)" -AppleLocale "$locale"
            deadline=$((SECONDS + ${wait%.*} + 30))
            until [[ -s "$snapshot" ]] || (( SECONDS > deadline )); do sleep 1; done
            sleep 1
            if [[ -s "$snapshot" ]]; then cp "$snapshot" "$out/$lang/mac/$id.png"; else echo "    ✗ no snapshot for $id" >&2; fi
            quit_mac
        done
    done
}

# Every simulator booted here is shut down again, however the script ends.
booted=()
mac_running=:
cleanup() {
    $mac_running
    for udid in ${booted[@]+"${booted[@]}"}; do
        xcrun simctl status_bar "$udid" clear 2>/dev/null || true
        xcrun simctl shutdown "$udid" 2>/dev/null || true
    done
}
trap cleanup EXIT

found=0
for entry in "${devices[@]}"; do
    IFS='|' read -r key type display <<< "$entry"
    [[ -z "$only_device" || "$key" == "$only_device" ]] || continue
    found=1
    if [[ "$key" == mac ]]; then capture_mac; else capture_device "$key" "$type" "$display"; fi
done
(( found )) || { echo "No device named '$only_device': iphone, duo, ipad or mac." >&2; exit 1; }
echo "✓ Raw screenshots in $out"
