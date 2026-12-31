#!/usr/bin/env bash
# Screenshots every Settings page and each practice's settings, for checking them as a whole, on
# the simulator `just screenshots` keeps, booted headless (Simulator.app never opens), into
# build/settings-audit/<lang>/<scene>.png. Its scenes are its own: the App Store's scene list
# (Design/AppStore/scenes.json) is left alone.
#
#   scripts/settings-capture.sh                         every scene, in English
#   scripts/settings-capture.sh fr                      in French (or es)
#   scripts/settings-capture.sh en fine-tuning,about    only those scenes
#   SETTINGS_CAPTURE_OUT=build/settings-audit/after scripts/settings-capture.sh
#                                                       into another folder, to compare with an earlier run
#
# A Debug build with its own bundle ID, no iCloud and sample sits, as for the App Store images.
# MEDITARING_DEBUG_TREE opens Settings or a practice's settings, MEDITARING_DEBUG_SETTINGS the page
# inside it (in a practice's settings: background, music, minuteBell or tones), and MEDITARING_DEBUG_SCROLL (center, bottom or a fraction) shows the rest of a long page.
set -euo pipefail
cd "$(dirname "$0")/.."

lang=${1:-en}
only_scenes=${2:-}
case "$lang" in
    en) locale=en_US ;;
    fr) locale=fr_FR ;;
    es) locale=es_ES ;;
    *) echo "No language named '$lang': en, fr or es." >&2; exit 1 ;;
esac
out=${SETTINGS_CAPTURE_OUT:-build/settings-audit/$lang}
derived=build-shots
bundle=com.sglavoie.meditaring.audit
app=$derived/Build/Products/Debug-iphonesimulator/Meditaring.app
type=iPhone-18-Pro

settings="MEDITARING_DEBUG_TREE=1:page=all,3:open=settings"
practice() { echo "MEDITARING_DEBUG_TREE=1:page=$1,3:open=practice"; }
# id|MEDITARING_DEBUG_* settings, `;`-separated|defaults written for this scene alone: key|type|value, `;`-separated
scenes=(
    "settings|$settings|"
    "settings-bottom|$settings;MEDITARING_DEBUG_SCROLL=bottom|"
    "settings-changed|$settings|returnSound|-string|bowl"
    "why|$settings;MEDITARING_DEBUG_SETTINGS=why|"
    "gestures|$settings;MEDITARING_DEBUG_SETTINGS=gestures|"
    "practices|$settings;MEDITARING_DEBUG_SETTINGS=practices|"
    "sit-lengths|$settings;MEDITARING_DEBUG_SETTINGS=sitLengths|"
    "sound-haptics|$settings;MEDITARING_DEBUG_SETTINGS=soundHaptics|"
    "return-sound|$settings;MEDITARING_DEBUG_SETTINGS=soundHaptics/returnSound|"
    "return-sound-bottom|$settings;MEDITARING_DEBUG_SETTINGS=soundHaptics/returnSound;MEDITARING_DEBUG_SCROLL=bottom|"
    "reminder|$settings;MEDITARING_DEBUG_SETTINGS=reminder|"
    "reminder-on|$settings;MEDITARING_DEBUG_SETTINGS=reminder|reminder.on|-bool|YES"
    "fine-tuning|$settings;MEDITARING_DEBUG_SETTINGS=fineTuning|"
    "fine-tuning-30|$settings;MEDITARING_DEBUG_SETTINGS=fineTuning;MEDITARING_DEBUG_SCROLL=0.3|"
    "fine-tuning-center|$settings;MEDITARING_DEBUG_SETTINGS=fineTuning;MEDITARING_DEBUG_SCROLL=center|"
    "fine-tuning-75|$settings;MEDITARING_DEBUG_SETTINGS=fineTuning;MEDITARING_DEBUG_SCROLL=0.75|"
    "fine-tuning-bottom|$settings;MEDITARING_DEBUG_SETTINGS=fineTuning;MEDITARING_DEBUG_SCROLL=bottom|"
    "your-sits|$settings;MEDITARING_DEBUG_SETTINGS=yourSits|"
    "your-sits-bottom|$settings;MEDITARING_DEBUG_SETTINGS=yourSits;MEDITARING_DEBUG_SCROLL=bottom|"
    "about|$settings;MEDITARING_DEBUG_SETTINGS=about|"
    "practice-natural|$(practice natural)|"
    "practice-natural-counting|$(practice natural)|breathCounting|-string|1,6,1,1"
    "practice-natural-counting-bottom|$(practice natural);MEDITARING_DEBUG_SCROLL=bottom|breathCounting|-string|1,6,1,1"
    "practice-cyclicSigh|$(practice cyclicSigh)|"
    "practice-cyclicSigh-bottom|$(practice cyclicSigh);MEDITARING_DEBUG_SCROLL=bottom|"
    "practice-cyclicSigh-guided|$(practice cyclicSigh);MEDITARING_DEBUG_SCROLL=0.6|guidedStart.cyclicSigh|-string|custom,8"
    "practice-box|$(practice box)|"
    "practice-box-center|$(practice box);MEDITARING_DEBUG_SCROLL=center|"
    "practice-box-bottom|$(practice box);MEDITARING_DEBUG_SCROLL=bottom|"
    "practice-box-changed|$(practice box)|boxTiming|-string|5,0,5,0"
    "practice-box-changed-bottom|$(practice box);MEDITARING_DEBUG_SCROLL=bottom|boxTiming|-string|5,0,5,0"
    "practice-cyclicSigh-tones|$(practice cyclicSigh);MEDITARING_DEBUG_SETTINGS=tones|"
    "practice-bodyScan|$(practice bodyScan)|"
    "practice-bodyScan-voice|$(practice bodyScan)|focusCue.bodyScan|-string|voice"
    "practice-lovingKindness|$(practice lovingKindness)|"
    "practice-lovingKindness-bottom|$(practice lovingKindness);MEDITARING_DEBUG_SCROLL=bottom|"
    "practice-openAwareness|$(practice openAwareness)|"
    "background-sound|$(practice natural);MEDITARING_DEBUG_SETTINGS=background|"
    "music|$(practice natural);MEDITARING_DEBUG_SETTINGS=music|"
    "background-sound-center|$(practice natural);MEDITARING_DEBUG_SETTINGS=background;MEDITARING_DEBUG_SCROLL=center|"
    "background-sound-bottom|$(practice natural);MEDITARING_DEBUG_SETTINGS=background;MEDITARING_DEBUG_SCROLL=bottom|"
    "minute-bell|$(practice natural);MEDITARING_DEBUG_SETTINGS=minuteBell|"
    "minute-bell-on|$(practice natural);MEDITARING_DEBUG_SETTINGS=minuteBell|minuteBell.natural|-bool|YES"
)

xcodegen generate --quiet
echo "Building…"
xcodebuild build -project Meditaring.xcodeproj -scheme Meditaring \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    MEDITARING_BUNDLE_ID=$bundle MEDITARING_DISPLAY_NAME=Meditaring \
    MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS='' MEDITARING_SAMPLE_DAYS=2555 -quiet

# The simulator `just screenshots` keeps, created there on first use.
name="Meditaring Shots ${type//-/ }"
udid=$(xcrun simctl list devices -j | jq -r --arg n "$name" '[.devices[][] | select(.name == $n)][0].udid // empty')
[[ -n "$udid" ]] || { echo "No simulator named $name: run \`just screenshots\` once to create it." >&2; exit 1; }

cleanup() {
    xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
    xcrun simctl status_bar "$udid" clear 2>/dev/null || true
    xcrun simctl shutdown "$udid" 2>/dev/null || true
}
trap cleanup EXIT

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100
# Seeded on a first launch, then told the introduction, hints and years have been seen.
xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" $bundle >/dev/null
sleep 15
xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
xcrun simctl spawn "$udid" defaults write $bundle introSeen -bool YES
xcrun simctl spawn "$udid" defaults write $bundle yearsCelebrated -int 99
xcrun simctl spawn "$udid" defaults write $bundle treeHintsSeen -string "tapRing,replay,explore"

mkdir -p "$out"
for scene in "${scenes[@]}"; do
    IFS='|' read -r id vars_raw keys <<< "$scene"
    [[ -z "$only_scenes" || ",$only_scenes," == *",$id,"* ]] || continue
    vars=()
    IFS=';' read -ra parts <<< "$vars_raw"
    for part in "${parts[@]}"; do vars+=("SIMCTL_CHILD_$part"); done
    written=()
    if [[ -n "$keys" ]]; then
        IFS='|' read -r key kind value <<< "$keys"
        xcrun simctl spawn "$udid" defaults write $bundle "$key" "$kind" "$value"
        written+=("$key")
    fi
    echo "  $id"
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    env "${vars[@]}" SIMCTL_CHILD_MEDITARING_DEBUG_HOUR=10 xcrun simctl launch "$udid" $bundle \
        -AppleLanguages "($lang)" -AppleLocale "$locale" >/dev/null
    sleep 10
    xcrun simctl io "$udid" screenshot --display=LCD "$out/$id.png" >/dev/null 2>&1
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    for key in ${written[@]+"${written[@]}"}; do
        xcrun simctl spawn "$udid" defaults delete $bundle "$key" 2>/dev/null || true
    done
done
echo "✓ Settings screenshots in $out"
