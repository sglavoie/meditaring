#!/usr/bin/env bash
# Screenshots the app in a pseudo-language, to find English the catalogs miss and text that gets
# cut once translated. Simulators boot headless (Simulator.app never opens), as for the App Store
# images, into build/l10n-pseudo/<pseudo>/<device>/<scene>.png.
#
#   scripts/l10n-pseudo.sh                 both pseudo-languages, both devices
#   scripts/l10n-pseudo.sh double          every catalog string twice over: any line left single is English
#   scripts/l10n-pseudo.sh rtl duo         right to left (layout only; no right-to-left language is planned)
#   scripts/l10n-pseudo.sh double iphone key,stats   only those scenes
#   scripts/l10n-pseudo.sh fr              a real translation, in French (or es), to walk its screens
#
# The Duo is captured folded, on its outer display, as `just screenshots` does.
set -euo pipefail
cd "$(dirname "$0")/.."

only_pseudo=${1:-}
only_device=${2:-}
only_scenes=${3:-}
out=build/l10n-pseudo
derived=build-shots
bundle=com.sglavoie.meditaring.pseudo
app=$derived/Build/Products/Debug-iphonesimulator/Meditaring.app

# name|app|language|launch arguments. The double-length app is a copy with its strings doubled by
# scripts/l10n-pseudo-strings.py, as iOS's -NSDoubleLocalizedStrings garbles every plural.
# The real languages are left out of a run with no argument; name one to capture it.
double_app=$out/Meditaring.app
pseudos=(
    "double|$double_app|en|"
    "rtl|$app|en|-AppleTextDirection YES -NSForceRightToLeftWritingDirection YES"
    "fr|$app|fr|-AppleLocale fr_FR"
    "es|$app|es|-AppleLocale es_ES"
)
real_languages=" fr es "
devices=(
    "iphone|iPhone-18-Pro|LCD"
    "duo|iPhone-Duo|LCD"
)
# id|seconds to wait|MEDITARING_DEBUG_* settings, `;`-separated|extra: plan (a starting plan under way)
scenes=(
    "home|8|MEDITARING_DEBUG_TREE=1:page=all;MEDITARING_DEBUG_HOUR=10|"
    "practice-page|8|MEDITARING_DEBUG_TREE=1:page=cyclicSigh;MEDITARING_DEBUG_HOUR=10|"
    "plan|8|MEDITARING_DEBUG_TREE=1:page=all;MEDITARING_DEBUG_HOUR=10|plan"
    "ring|8|MEDITARING_DEBUG_TREE=1:page=all,4:select=3;MEDITARING_DEBUG_HOUR=10|"
    "sit|11|MEDITARING_DEBUG_BEGIN=cyclicSigh:5;MEDITARING_DEBUG_SIT=mood=1|"
    "summary|80|MEDITARING_DEBUG_BEGIN=cyclicSigh:1;MEDITARING_DEBUG_SIT=mood=1,10:return,24:return,39:return,51:return,open;MEDITARING_DEBUG_HOUR=10|"
    "explore|12|MEDITARING_DEBUG_TREE=1:page=all,3:explore;MEDITARING_DEBUG_HOUR=10|"
    "year|16|MEDITARING_DEBUG_YEAR=3;MEDITARING_DEBUG_HOUR=10|"
    "settings|7|MEDITARING_DEBUG_TREE=1:page=all,3:open=settings|"
    "practice-settings|7|MEDITARING_DEBUG_TREE=1:page=box,3:open=practice|"
    "guide|7|MEDITARING_DEBUG_TREE=1:page=all,3:open=guide|"
    "guide-practice|7|MEDITARING_DEBUG_TREE=1:page=lovingKindness,3:open=guide|"
    "last-sit|7|MEDITARING_DEBUG_TREE=1:page=all,3:open=sit|"
    "key|7|MEDITARING_DEBUG_TREE=1:page=all,3:open=key|"
    "stats|8|MEDITARING_DEBUG_TREE=1:page=all,3:open=stats|"
    "intro|14|MEDITARING_DEBUG_TREE=3:open=intro|"
)

xcodegen generate --quiet
echo "Building…"
xcodebuild build -project Meditaring.xcodeproj -scheme Meditaring \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
    MEDITARING_BUNDLE_ID=$bundle MEDITARING_DISPLAY_NAME=Meditaring \
    MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS='' MEDITARING_SAMPLE_DAYS=2555 -quiet
mkdir -p "$out"
rm -rf "$double_app"
cp -R "$app" "$double_app"
scripts/l10n-pseudo-strings.py "$double_app"

# The simulators `just screenshots` keeps, created there on first use.
simulator_for() {
    local name="Meditaring Shots ${1//-/ }" udid
    udid=$(xcrun simctl list devices -j | jq -r --arg n "$name" '[.devices[][] | select(.name == $n)][0].udid // empty')
    [[ -n "$udid" ]] || { echo "No simulator named $name: run \`just screenshots\` once to create it." >&2; exit 1; }
    echo "$udid"
}

booted=()
cleanup() {
    for udid in ${booted[@]+"${booted[@]}"}; do
        xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
        xcrun simctl shutdown "$udid" 2>/dev/null || true
    done
}
trap cleanup EXIT

capture() {
    local key=$1 type=$2 display=$3 udid
    udid=$(simulator_for "$type")
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcrun simctl bootstatus "$udid" -b >/dev/null
    booted+=("$udid")
    xcrun simctl ui "$udid" appearance light
    # Seeded on a first launch, then told the introduction, hints and years have been seen.
    xcrun simctl uninstall "$udid" $bundle 2>/dev/null || true
    xcrun simctl install "$udid" "$app"
    xcrun simctl launch "$udid" $bundle >/dev/null
    sleep 15
    xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
    xcrun simctl spawn "$udid" defaults write $bundle introSeen -bool YES
    xcrun simctl spawn "$udid" defaults write $bundle yearsCelebrated -int 99
    xcrun simctl spawn "$udid" defaults write $bundle treeHintsSeen -string "tapRing,replay,explore"

    local entry pkey papp plang pargs id wait vars_raw extra
    for entry in "${pseudos[@]}"; do
        IFS='|' read -r pkey papp plang pargs <<< "$entry"
        if [[ -z "$only_pseudo" ]]; then
            [[ "$real_languages" != *" $pkey "* ]] || continue
        else
            [[ "$pkey" == "$only_pseudo" ]] || continue
        fi
        # Over the seeded install, so its sample sits stay.
        xcrun simctl install "$udid" "$papp"
        echo "▸ $pkey on $key ($type)"
        mkdir -p "$out/$pkey/$key"
        for scene in "${scenes[@]}"; do
            IFS='|' read -r id wait vars_raw extra <<< "$scene"
            [[ -z "$only_scenes" || ",$only_scenes," == *",$id,"* ]] || continue
            local vars=()
            IFS=';' read -ra parts <<< "$vars_raw"
            for part in "${parts[@]}"; do vars+=("SIMCTL_CHILD_$part"); done
            if [[ "$extra" == plan ]]; then
                xcrun simctl spawn "$udid" defaults write $bundle startingPlanStartedAt -float "$(( $(date +%s) - 3 * 86400 ))"
            fi
            echo "  $id (${wait}s)"
            xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
            # shellcheck disable=SC2086 # the pseudo-language's arguments are split on purpose
            env "${vars[@]}" xcrun simctl launch "$udid" $bundle -AppleLanguages "($plang)" $pargs >/dev/null
            sleep "$wait"
            xcrun simctl io "$udid" screenshot --display="$display" "$out/$pkey/$key/$id.png" >/dev/null 2>&1
            xcrun simctl terminate "$udid" $bundle 2>/dev/null || true
            if [[ "$extra" == plan ]]; then
                xcrun simctl spawn "$udid" defaults write $bundle startingPlanStartedAt -float 0
            fi
        done
    done
}

found=0
for entry in "${devices[@]}"; do
    IFS='|' read -r key type display <<< "$entry"
    [[ -z "$only_device" || "$key" == "$only_device" ]] || continue
    found=1
    capture "$key" "$type" "$display"
done
(( found )) || { echo "No device named '$only_device': iphone or duo." >&2; exit 1; }
echo "✓ Screenshots in $out"
