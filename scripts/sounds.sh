#!/usr/bin/env bash
# Renders the app's synthesized sounds to build-sounds/NAME.wav with the app's own code, built as a
# small Mac Catalyst command-line tool: no simulator, nothing on screen.
#
#   scripts/sounds.sh list [PATTERN...]           what there is, by file name
#   scripts/sounds.sh render [PATTERN...]         render all, or those matching (globs work)
#   scripts/sounds.sh play [PATTERN...]           render, then play each in turn
#   scripts/sounds.sh compare [PATTERN...]        play the last different render, then the new one
#
# The tool is rebuilt whenever one of the app's sources it uses changes, so tweak a sound in the
# app, then render it again by name.
set -euo pipefail

cd "$(dirname "$0")/.."
out=build-sounds
bin=$out/.bin/render-sounds

# Everything the synthesis touches, and nothing that needs the app around it.
sources=(
    scripts/sounds/main.swift
    Meditaring/App/Hardware.swift
    Meditaring/Model/{BackgroundSound,BreathSound,BreathTones,MinuteBell,Pause,ReturnSound,ScanPattern,SessionMode,SitCues,SplitMix64}.swift
    Meditaring/Session/{AudioClock,BellSynth,BowlMeditation,BowlMeditationPlayer,BowlShapeTuned,BreathClips,BreathPattern}.swift
    Meditaring/Session/{BreathSets,BreathTimbres,CountBell,CueVoice,CueVoice+Sounds,DebugAudio,DebugSoundtrack}.swift
    Meditaring/Session/{FocusClips,FocusSpeech,LaunchSound,NoiseGenerator,ReturnChime,ReturnSounds}.swift
    Meditaring/Session/{SessionPlan,SingingBowl,SpatialSound,VoiceSets}.swift
)

build() {
    local stale=0
    [[ -x $bin ]] || stale=1
    if (( !stale )); then
        for f in "${sources[@]}"; do [[ $f -nt $bin ]] && { stale=1; break; }; done
    fi
    (( stale )) || return 0
    echo "Building the sound renderer…" >&2
    mkdir -p "$(dirname "$bin")"
    local sdk support
    sdk=$(xcrun -sdk macosx --show-sdk-path)
    support=$sdk/System/iOSSupport
    # Optimized, so a five-minute bowl meditation renders in seconds. Debug code paths stay in.
    xcrun -sdk macosx swiftc -O -D DEBUG -swift-version 6 -target arm64-apple-ios18.0-macabi \
        -Fsystem "$support/System/Library/Frameworks" -I "$support/usr/include" -L "$support/usr/lib" \
        "${sources[@]}" -o "$bin"
}

# SOUNDS_PLAYER plays each file; afplay by default, at the level the app plays it.
play() {
    local file
    for file in "$@"; do
        echo "▶ $(basename "$file")"
        ${SOUNDS_PLAYER:-afplay} "$file"
    done
}

# Renders, showing each line as it's written, and collects the files rendered into `files`.
render_collect() {
    files=()
    while IFS= read -r line; do
        echo "$line"
        files+=("${line%%.wav*}.wav")
    done < <("$bin" render --out "$out" "$@")
    # The renderer has said why when nothing matched.
    (( ${#files[@]} )) || exit 1
}

command=${1:-render}
(( $# )) && shift
build
case $command in
    list) "$bin" list "$@" ;;
    render) "$bin" render --out "$out" "$@" ;;
    play)
        render_collect "$@"
        play "${files[@]}"
        ;;
    compare)
        render_collect "$@"
        for f in "${files[@]}"; do
            old=$out/previous/$(basename "$f")
            if [[ -f $old ]]; then echo "Before:"; play "$old"; else echo "No earlier render of $(basename "$f")."; fi
            echo "After:"; play "$f"
        done
        ;;
    *) echo "Unknown command: $command (list, render, play or compare)" >&2; exit 2 ;;
esac
