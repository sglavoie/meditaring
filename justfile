# Meditaring tasks. Run `just` to list them.

set shell := ["bash", "-euo", "pipefail", "-c"]

project := "Meditaring.xcodeproj"
scheme := "Meditaring"
bundle_id := "com.sglavoie.meditaring"
derived := "build"
# The dev variant installs beside the real app, with its own data.
dev_bundle_id := bundle_id + ".dev"
dev_derived := "build-dev"
# A 3-minute sit in the dev variant starts this many seconds before its end, to test the finish quickly.
# Its sits stay on the device: sample history reseeded on every install must never reach iCloud.
# So it also signs without the iCloud entitlements, which its provisioning profile doesn't carry.
dev_settings := "PRODUCT_BUNDLE_IDENTIFIER=" + dev_bundle_id + " MEDITARING_DISPLAY_NAME='Meditaring Dev' MEDITARING_FAST_FINISH_SECONDS=5 MEDITARING_CLOUDKIT_CONTAINER='' CODE_SIGN_ENTITLEMENTS=''"
# Signing team for device builds. Override with MEDITARING_TEAM.
team := env("MEDITARING_TEAM", "MH33GYKDAW")
# Simulator used by `build`, `test` and `sim`. Override with MEDITARING_SIMULATOR.
simulator := env("MEDITARING_SIMULATOR", "iPhone 18 Pro")

[private]
default:
    @just --list

# Regenerate the Xcode project from project.yml
gen:
    xcodegen generate --quiet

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
        -allowProvisioningUpdates DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic -quiet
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
        -allowProvisioningUpdates DEVELOPMENT_TEAM={{team}} CODE_SIGN_STYLE=Automatic \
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

# Render the app icon and launch screen PNGs from the SVG sources in Design/Logo
icon:
    #!/usr/bin/env bash
    set -euo pipefail
    out=Meditaring/Assets.xcassets/AppIcon.appiconset
    resvg -w 1024 -h 1024 --background "#142029" Design/Logo/app-icon.svg "$out/AppIcon.png"
    resvg -w 1024 -h 1024 Design/Logo/app-icon-dark.svg "$out/AppIcon-Dark.png"
    resvg -w 1024 -h 1024 Design/Logo/app-icon-tinted.svg "$out/AppIcon-Tinted.png"
    # The light icon must have no alpha channel, or App Store validation rejects it.
    sips -s format jpeg -s formatOptions 100 "$out/AppIcon.png" --out "$out/AppIcon.jpg" >/dev/null
    sips -s format png "$out/AppIcon.jpg" --out "$out/AppIcon.png" >/dev/null
    rm "$out/AppIcon.jpg"
    # The launch screen's drop, the first frame of the opening ripple.
    drop=Meditaring/Assets.xcassets/LaunchDrop.imageset
    resvg -w 336 -h 336 Design/Logo/launch-drop.svg "$drop/LaunchDrop@2x.png"
    resvg -w 504 -h 504 Design/Logo/launch-drop.svg "$drop/LaunchDrop@3x.png"

# List paired iPhones and available simulators
devices:
    xcrun devicectl list devices
    @echo
    xcrun simctl list devices available | grep -E "^--|{{simulator}}"

# Open the project in Xcode
open: gen
    open {{project}}

# Remove build output and the generated project
clean:
    rm -rf {{derived}} {{dev_derived}} {{project}}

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
